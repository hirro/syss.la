import Foundation

/// Maps records to files in the data repository, as described in shared/README.md.
enum StorageLayout {
    static let customersPath = "customers/customers.json"
    static let projectsPath = "projects/projects.json"
    static let entriesFolder = "timeentries/"

    static func isDataFile(_ path: String) -> Bool {
        path == customersPath || path == projectsPath || isEntriesFile(path)
    }

    static func isEntriesFile(_ path: String) -> Bool {
        path.wholeMatch(of: /timeentries\/\d{4}-\d{2}-\d{2}\.json/) != nil
    }

    static func entriesPath(for entry: TimeEntry) -> String {
        entriesFolder + Timestamp.string(from: entry.start).prefix(10) + ".json"
    }

    /// The contents of the data files that were read from the repository.
    struct Snapshot {
        var records = Records()
        /// Older copies of entries that were found in more than one file.
        var duplicates: [TimeEntry] = []
        fileprivate var files: [String: Contents] = [:]
    }

    fileprivate enum Contents: Equatable {
        case customers([Customer])
        case projects([Project])
        case entries([TimeEntry])

        func encoded() throws -> Data {
            switch self {
            case .customers(let customers): try StorageJSON.encode(customers)
            case .projects(let projects): try StorageJSON.encode(projects)
            case .entries(let entries): try StorageJSON.encode(entries)
            }
        }

        /// Whether both hold the same records, in any order.
        func matches(_ other: Contents) -> Bool {
            switch (self, other) {
            case (.customers(let a), .customers(let b)): a.count == b.count && a.byID == b.byID
            case (.projects(let a), .projects(let b)): a.count == b.count && a.byID == b.byID
            case (.entries(let a), .entries(let b)): a.count == b.count && a.byID == b.byID
            default: false
            }
        }
    }

    static func read(_ files: [String: Data]) throws -> Snapshot {
        var snapshot = Snapshot()
        for (path, data) in files.sorted(by: { $0.key < $1.key }) {
            do {
                if path == customersPath {
                    snapshot.records.customers = try StorageJSON.decode([Customer].self, from: data)
                    snapshot.files[path] = .customers(snapshot.records.customers)
                } else if path == projectsPath {
                    snapshot.records.projects = try StorageJSON.decode([Project].self, from: data)
                    snapshot.files[path] = .projects(snapshot.records.projects)
                } else if isEntriesFile(path) {
                    let entries = try StorageJSON.decode([TimeEntry].self, from: data)
                    snapshot.records.entries += entries
                    snapshot.files[path] = .entries(entries)
                }
            } catch {
                throw SyncError.unreadableFile(path: path, reason: describe(error))
            }
        }

        var kept: [String: TimeEntry] = [:]
        for entry in snapshot.records.entries {
            guard let other = kept[entry.id] else {
                kept[entry.id] = entry
                continue
            }
            let (older, newer) = entry.start >= other.start ? (other, entry) : (entry, other)
            kept[entry.id] = newer
            snapshot.duplicates.append(older)
        }
        snapshot.records.entries = sorted(Array(kept.values))
        return snapshot
    }

    /// The files to write so that the repository holds `records`. A nil value deletes the file.
    static func changes(from snapshot: Snapshot, to records: Records) throws -> [String: Data?] {
        var wanted: [String: Contents] = [:]
        if !records.customers.isEmpty {
            wanted[customersPath] = .customers(records.customers.sorted { ($0.name, $0.id) < ($1.name, $1.id) })
        }
        if !records.projects.isEmpty {
            wanted[projectsPath] = .projects(records.projects.sorted { ($0.name, $0.id) < ($1.name, $1.id) })
        }
        for (path, entries) in Dictionary(grouping: records.entries, by: entriesPath(for:)) {
            wanted[path] = .entries(sorted(entries))
        }

        var changes: [String: Data?] = [:]
        for (path, contents) in wanted {
            if let current = snapshot.files[path], current.matches(contents) { continue }
            changes[path] = try contents.encoded()
        }
        for path in snapshot.files.keys where isEntriesFile(path) && wanted[path] == nil {
            changes.updateValue(nil, forKey: path)
        }
        return changes
    }

    static func sorted(_ entries: [TimeEntry]) -> [TimeEntry] {
        entries.sorted { ($0.start, $0.id) < ($1.start, $1.id) }
    }

    private static func describe(_ error: Error) -> String {
        switch error {
        case DecodingError.keyNotFound(let key, let context):
            "\"\(key.stringValue)\" is missing at \(position(context))"
        case DecodingError.typeMismatch(_, let context), DecodingError.valueNotFound(_, let context),
            DecodingError.dataCorrupted(let context):
            "\(context.debugDescription) at \(position(context))"
        default: error.localizedDescription
        }
    }

    private static func position(_ context: DecodingError.Context) -> String {
        let path = context.codingPath.map { $0.intValue.map { "item \($0 + 1)" } ?? $0.stringValue }
        return path.isEmpty ? "the top level" : path.joined(separator: ", ")
    }
}
