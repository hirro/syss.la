import Foundation
import Testing

@testable import SysslaCore

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

@Suite struct ImportTests {
    /// Answers like the GitHub API for a repository with these files.
    private func repository(
        _ files: [String: Data], isEmpty: Bool = false, truncated: Bool = false, token: String = "secret"
    ) -> GitHubRepository {
        @Sendable func json(_ object: Any, _ status: Int = 200) throws -> (Data, Int) {
            (try JSONSerialization.data(withJSONObject: object), status)
        }
        let paths = files.keys.sorted()
        return GitHubRepository(name: "jim/hours", token: token) { request in
            #expect(request.httpMethod == "GET")
            guard request.value(forHTTPHeaderField: "Authorization") == "Bearer secret" else {
                return try json(["message": "Bad credentials"], 401)
            }
            let path = String(request.url!.path.dropFirst("/repos/jim/hours".count))
            switch path {
            case "":
                return try json(["default_branch": "main"])
            case "/git/trees/main":
                if isEmpty { return try json(["message": "Git Repository is empty."], 409) }
                let items = paths.enumerated().map { ["path": $1, "type": "blob", "sha": "\($0)"] }
                return try json(["tree": items, "truncated": truncated])
            default:
                let data = files[paths[Int(path.dropFirst("/git/blobs/".count))!]]!
                return try json(["content": data.base64EncodedString(options: .lineLength64Characters)])
            }
        }!
    }

    @Test func importsTheSharedExamples() async throws {
        var files = try exampleFiles()
        files["README.md"] = Data("hello".utf8)
        files["time/2025-11.json"] = Data("not read".utf8)
        let hours = try await HoursImport(from: repository(files))
        #expect(hours.records.customers.count == 3)
        #expect(hours.records.projects.count == 2)
        #expect(hours.records.entries.count == 6)
        #expect(hours.duplicates.isEmpty)
    }

    @Test func anEmptyRepositoryHasNoHours() async throws {
        #expect(try await HoursImport(from: repository([:], isEmpty: true)).records == Records())
    }

    @Test func aFailedImportSaysWhy() async throws {
        let files = try exampleFiles()
        await #expect(throws: ImportError.http(status: 401, "Bad credentials")) {
            try await HoursImport(from: repository(files, token: "wrong"))
        }
        await #expect(throws: ImportError.tooManyFiles) {
            try await HoursImport(from: repository(files, truncated: true))
        }
    }

    @Test func importingAgainKeepsEdits() throws {
        let imported = Records(
            customers: [Customer(id: "c", name: "Acme")], entries: [entry("1"), entry("2")])
        var records = Records()
        #expect(records.addMissing(from: imported) == 2)
        records.entries.upsert(entry("1", note: "edited"))
        records.customers.upsert(Customer(id: "c", name: "Acme Corp"))
        let edited = records
        #expect(records.addMissing(from: imported) == 0)
        #expect(records == edited)
    }

    @Test func namesTheFileThatIsBroken() {
        let files = ["timeentries/2025-11-10.json": Data(#"[{"id": "1", "customerId": "c"}]"#.utf8)]
        #expect {
            try HoursImport(files: files)
        } throws: { error in
            let text = error.localizedDescription
            return text.contains("2025-11-10.json") && text.contains("start") && text.contains("item 1")
        }
    }

    @Test func keepsTheLatestCopyOfADuplicate() throws {
        func file(_ start: String) -> Data {
            Data(#"[{"id": "1", "customerId": "c", "start": "\#(start)", "projectId": null}]"#.utf8)
        }
        let hours = try HoursImport(files: [
            "timeentries/2025-11-09.json": file("2025-11-09T08:00:00Z"),
            "timeentries/2025-11-10.json": file("2025-11-10T09:00:00.123+01:00"),
        ])
        #expect(hours.records.entries.map(\.start) == [date("2025-11-10T08:00:00.123Z")])
        #expect(hours.duplicates.map(\.start) == [date("2025-11-09T08:00:00Z")])
    }

    @Test func checksRepositoryNames() {
        #expect(GitHubRepository(name: "hirro/my.hours", token: "") != nil)
        for name in ["", "hirro", "a/b/c", "a/b?x", "https://github.com/a/b"] {
            #expect(GitHubRepository(name: name, token: "") == nil)
        }
    }
}
