import Foundation

@testable import SysslaCore

/// shared/ at the root of the repository.
let sharedFolder = URL(filePath: #filePath)
    .deletingLastPathComponent().appending(path: "../../../../shared").standardized

/// The example data files, by their path in the data repository.
func exampleFiles() throws -> [String: Data] {
    var files: [String: Data] = [:]
    for folder in ["customers", "projects", "timeentries"] {
        let directory = sharedFolder.appending(path: "examples/\(folder)")
        for name in try FileManager.default.contentsOfDirectory(atPath: directory.path) {
            files["\(folder)/\(name)"] = try Data(contentsOf: directory.appending(path: name))
        }
    }
    return files
}

func date(_ text: String) -> Date { Timestamp.date(from: text)! }

func entry(
    _ id: String, _ start: String = "2025-11-10T08:00:00Z", minutes: Double = 60, note: String? = nil
) -> TimeEntry {
    let start = date(start)
    return TimeEntry(
        id: id, customerId: "c", start: start, end: start.addingTimeInterval(minutes * 60), note: note)
}
