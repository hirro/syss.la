#if canImport(SwiftData)
import Foundation
import Testing

@testable import SysslaCore

@MainActor @Suite struct StoreTests {
    private func sorted(_ state: AppState) -> AppState {
        var state = state
        state.records.customers.sort { $0.id < $1.id }
        state.records.projects.sort { $0.id < $1.id }
        state.records.entries.sort { $0.id < $1.id }
        return state
    }

    @Test func everythingSurvivesClosingTheApp() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "test.store")

        var state = AppState(records: example)
        state.startTimer(customerId: "a", projectId: "p", note: "x", at: .now)
        try Store(url: url).save(state)
        #expect(sorted(try Store(url: url).load()) == sorted(state))

        // Change, add and delete in a later run.
        let store = try Store(url: url)
        state = try store.load()
        state.records.customers[0].rate = 1234.5
        let removed = state.records.entries.removeLast()
        state.stopTimer(at: .now)
        try store.save(state)
        let reopened = try Store(url: url).load()
        #expect(sorted(reopened) == sorted(state))
        #expect(!reopened.records.entries.contains { $0.id == removed.id })
        #expect(reopened.activeTimer == nil)
    }

    @Test func stoppingATimerLeavesTheOneFromAnotherDevice() throws {
        let store = try Store(url: nil)
        var (older, newer) = (AppState(), AppState())
        older.startTimer(customerId: "a", projectId: nil, note: nil, at: date("2025-11-10T08:00:00Z"))
        newer.startTimer(customerId: "b", projectId: nil, note: nil, at: date("2025-11-10T09:00:00Z"))
        try store.save(older)
        try store.addTimerFromAnotherDevice(newer.activeTimer!)

        var state = try store.load()
        #expect(state.activeTimer?.customerId == "b")
        state.stopTimer(at: date("2025-11-10T10:00:00Z"))
        try store.save(state)
        #expect(try store.load().activeTimer?.customerId == "a")
    }

    @Test func savingOneChangeLeavesTheRestAlone() throws {
        let store = try Store(url: nil)
        var state = AppState(records: Records(entries: [entry("1"), entry("2")]))
        try store.save(state)
        state.records.entries.upsert(entry("2", note: "edited"))
        try store.save(state)
        try store.save(state)
        #expect(sorted(try store.load()) == state)
    }
}
#endif
