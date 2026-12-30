import Foundation
import Testing

@testable import SysslaCore

@Suite struct FormatTests {
    @Test func readsTheSharedExamples() throws {
        let snapshot = try StorageLayout.read(exampleFiles())
        #expect(snapshot.records.customers.count == 3)
        #expect(snapshot.records.projects.count == 2)
        #expect(snapshot.records.entries.count == 6)
        #expect(snapshot.duplicates.isEmpty)
    }

    @Test func unchangedRecordsRewriteNothing() throws {
        let snapshot = try StorageLayout.read(exampleFiles())
        #expect(try StorageLayout.changes(from: snapshot, to: snapshot.records).isEmpty)
    }

    @Test func recordsSurviveWritingAndReading() throws {
        let records = try StorageLayout.read(exampleFiles()).records
        let written = try StorageLayout.changes(from: .init(), to: records).compactMapValues { $0 }
        #expect(Set(written.keys) == Set(try exampleFiles().keys))
        let read = try StorageLayout.read(written).records
        #expect(read.entries == records.entries)
        #expect(read.customers.byID == records.customers.byID)
        #expect(read.projects.byID == records.projects.byID)
    }

    @Test func everyMillisecondSurvives() {
        for millisecond in 0..<1000 {
            let text = "2025-11-09T20:00:00.\(String(1000 + millisecond).dropFirst())Z"
            #expect(Timestamp.string(from: date(text)) == text)
        }
    }

    @Test func writesUTCAndLeavesOutMissingValues() throws {
        let json = String(decoding: try StorageJSON.encode([entry("1", "2025-11-10T00:30:00+01:00")]), as: UTF8.self)
        #expect(json.contains("2025-11-09T23:30:00.000Z"))
        #expect(!json.contains("projectId"))
        #expect(StorageLayout.entriesPath(for: entry("1", "2025-11-10T00:30:00+01:00")) == "timeentries/2025-11-09.json")
    }

    @Test func namesTheFileThatIsBroken() {
        let files = ["timeentries/2025-11-10.json": Data(#"[{"id": "1", "customerId": "c"}]"#.utf8)]
        #expect {
            try StorageLayout.read(files)
        } throws: { error in
            let text = error.localizedDescription
            return text.contains("2025-11-10.json") && text.contains("start") && text.contains("item 1")
        }
    }

    @Test func keepsTheLatestCopyOfADuplicate() throws {
        let old = entry("1", "2025-11-09T08:00:00Z")
        let new = entry("1", "2025-11-10T08:00:00Z")
        let snapshot = try StorageLayout.read([
            "timeentries/2025-11-09.json": StorageJSON.encode([old]),
            "timeentries/2025-11-10.json": StorageJSON.encode([new]),
        ])
        #expect(snapshot.records.entries == [new])
        #expect(snapshot.duplicates == [old])
        let changes = try StorageLayout.changes(from: snapshot, to: snapshot.records)
        #expect(changes == ["timeentries/2025-11-09.json": nil])
    }
}
