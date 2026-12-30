import Foundation
import Testing

@testable import SysslaCore

@Suite struct SyncTests {
    private let path = "timeentries/2025-11-10.json"

    private func json(_ entries: TimeEntry...) throws -> String {
        String(decoding: try StorageJSON.encode(entries), as: UTF8.self)
    }

    private func synced(_ github: FakeGitHub, _ state: AppState) async throws -> AppState {
        var new = state
        new.apply(try await state.sync(with: github.repository), startedFrom: state, at: .now)
        return new
    }

    private func device(_ entries: [TimeEntry] = []) -> AppState {
        var state = AppState(records: Records(entries: entries))
        state.connect(to: "jim/hours")
        return state
    }

    @Test func setsUpAnEmptyRepository() async throws {
        let github = FakeGitHub(isEmpty: true)
        let state = try await synced(github, device([entry("1")]))
        #expect(await github.files.keys.contains(path))
        #expect(!state.hasUnsyncedChanges)
    }

    @Test func downloadsExistingDataWithoutChangingIt() async throws {
        let files = try exampleFiles().mapValues { String(decoding: $0, as: UTF8.self) }
            .merging(["README.md": "hello", "todos/active.json": "[]"]) { a, _ in a }
        let github = FakeGitHub(files: files)
        var state = try await synced(github, device())
        #expect(state.records.entries.count == 6)
        #expect(await github.files == files)
        #expect(await github.messages.isEmpty)

        // The next sync only downloads what changed.
        let before = await github.downloads
        state.records.entries.append(entry("new", "2025-12-01T08:00:00Z"))
        state = try await synced(github, state)
        #expect(await github.downloads == before)
        #expect(await github.messages == ["Update 2025-12-01"])
        #expect(await github.files["README.md"] == "hello")
    }

    @Test func combinesChangesFromTwoDevices() async throws {
        let github = FakeGitHub()
        var phone = try await synced(github, device([entry("1"), entry("2"), entry("3")]))
        var other = try await synced(github, device())
        #expect(other.records == phone.records)

        phone.records.entries.upsert(entry("1", note: "phone"))
        phone.records.entries.removeAll { $0.id == "3" }
        other.records.entries.upsert(entry("2", note: "other"))
        other = try await synced(github, other)
        phone = try await synced(github, phone)
        other = try await synced(github, other)

        #expect(phone.records == other.records)
        #expect(phone.records.entries == [entry("1", note: "phone"), entry("2", note: "other")])
    }

    @Test func anEditBeatsADeletionAndTheDeviceWinsAConflict() async throws {
        let github = FakeGitHub()
        var state = try await synced(github, device([entry("1"), entry("2"), entry("3")]))
        await github.push(path, try json(entry("1", note: "github"), entry("2", note: "github")))
        state.records.entries.removeAll { $0.id == "1" }
        state.records.entries.upsert(entry("2", note: "phone"))
        state.records.entries.upsert(entry("3", note: "phone"))
        state = try await synced(github, state)
        #expect(state.records.entries.map(\.note) == ["github", "phone", "phone"])
    }

    @Test func movesAndDeletesFiles() async throws {
        let github = FakeGitHub()
        var state = try await synced(github, device([entry("1")]))
        state.records.entries = [entry("1", "2025-11-11T08:00:00Z")]
        state = try await synced(github, state)
        #expect(await github.files.keys.sorted() == ["timeentries/2025-11-11.json"])
        state.records.entries = []
        state = try await synced(github, state)
        #expect(await github.files.isEmpty)
    }

    @Test func mergesAgainWhenSomeoneElsePushesFirst() async throws {
        let github = FakeGitHub()
        await github.pushDuringNextCommit(path, try json(entry("theirs")))
        let state = try await synced(github, device([entry("mine")]))
        #expect(Set(state.records.entries.map(\.id)) == ["mine", "theirs"])
        #expect(await github.messages.count == 1)
    }

    @Test func keepsChangesMadeDuringASync() async throws {
        let github = FakeGitHub(files: [path: try json(entry("theirs"))])
        let start = device([entry("1"), entry("2")])
        let result = try await start.sync(with: github.repository)
        var state = start
        state.records.entries.removeAll { $0.id == "1" }
        state.records.entries.append(entry("3"))
        state.apply(result, startedFrom: start, at: .now)
        #expect(state.records.entries.map(\.id) == ["2", "3", "theirs"])
        #expect(state.hasUnsyncedChanges)

        state = try await synced(github, state)
        #expect(!state.hasUnsyncedChanges)
        #expect(await github.files[path]?.contains("\"1\"") == false)
    }

    @Test func putsBackCustomersThatTheExpoAppLeftOut() async throws {
        let github = FakeGitHub()
        var state = device()
        state.records.customers = [Customer(id: "c", name: "Acme", archived: true)]
        state = try await synced(github, state)
        await github.push(StorageLayout.customersPath, "[]")
        state = try await synced(github, state)
        #expect(state.records.customers.map(\.id) == ["c"])
        #expect(await github.files[StorageLayout.customersPath]?.contains("Acme") == true)
    }

    @Test func leavesABrokenFileAlone() async throws {
        let github = FakeGitHub(files: [path: "[{"])
        await #expect(throws: SyncError.self) { try await device([entry("1")]).sync(with: github.repository) }
        #expect(await github.files == [path: "[{"])
    }

    @Test func startingANewTimerSavesTheRunningOne() {
        var state = AppState()
        let start = date("2025-11-10T08:00:00Z")
        state.startTimer(customerId: "a", projectId: nil, note: nil, at: start)
        state.startTimer(customerId: "b", projectId: nil, note: nil, at: start.addingTimeInterval(1800))
        #expect(state.records.entries.map(\.customerId) == ["a"])
        #expect(state.records.entries.map(\.billableMinutes) == [30])
        #expect(state.activeTimer?.customerId == "b")
    }

    @Test func theDeviceFileSurvivesSavingAndReading() async throws {
        var state = try await synced(FakeGitHub(), device([entry("1")]))
        state.startTimer(customerId: "a", projectId: nil, note: "x", at: .now)
        state.lastSync = date("2025-11-10T08:00:00Z")
        #expect(try StorageJSON.decode(AppState.self, from: StorageJSON.encode(state)) == state)
    }

    @Test func checksRepositoryNames() {
        #expect(GitHubRepository(name: "hirro/my.hours", token: "") != nil)
        for name in ["", "hirro", "a/b/c", "a/b?x", "https://github.com/a/b"] {
            #expect(GitHubRepository(name: name, token: "") == nil)
        }
    }
}
