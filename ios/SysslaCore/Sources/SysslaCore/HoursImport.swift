import Foundation

/// Reads the data that the old app stored in a GitHub repository. See shared/README.md.
public struct HoursImport: Sendable {
    public private(set) var records = Records()
    /// Older copies of entries that were found in more than one file. They are left out.
    public private(set) var duplicates: [TimeEntry] = []

    private static let customersPath = "customers/customers.json"
    private static let projectsPath = "projects/projects.json"
    private static let parallelDownloads = 6

    private static func isDataFile(_ path: String) -> Bool {
        path == customersPath || path == projectsPath
            || path.wholeMatch(of: /timeentries\/\d{4}-\d{2}-\d{2}\.json/) != nil
    }

    /// Downloads and reads everything, or throws without returning a part of it.
    public init(from repository: GitHubRepository) async throws {
        guard let tree = try await repository.tree() else {
            try self.init(files: [:])
            return
        }
        guard !tree.truncated else { throw ImportError.tooManyFiles }
        var items = tree.tree.filter { $0.type == "blob" && Self.isDataFile($0.path) }.makeIterator()

        var files: [String: Data] = [:]
        try await withThrowingTaskGroup(of: (String, Data).self) { group in
            func addNext() {
                guard let item = items.next() else { return }
                group.addTask { (item.path, try await repository.blob(item.sha)) }
            }
            for _ in 0..<Self.parallelDownloads { addNext() }
            while let (path, data) = try await group.next() {
                files[path] = data
                addNext()
            }
        }
        try self.init(files: files)
    }

    /// Reads file contents by path. Other files are ignored.
    init(files: [String: Data]) throws {
        var entries: [TimeEntry] = []
        for (path, data) in files.sorted(by: { $0.key < $1.key }) where Self.isDataFile(path) {
            do {
                switch path {
                case Self.customersPath: records.customers = try Self.decode(data)
                case Self.projectsPath: records.projects = try Self.decode(data)
                default: entries += try Self.decode(data)
                }
            } catch {
                throw ImportError.unreadableFile(path: path, reason: Self.describe(error))
            }
        }

        var kept: [String: TimeEntry] = [:]
        for entry in entries {
            guard let other = kept[entry.id] else {
                kept[entry.id] = entry
                continue
            }
            let (older, newer) = entry.start >= other.start ? (other, entry) : (entry, other)
            kept[entry.id] = newer
            duplicates.append(older)
        }
        records.entries = kept.values.sorted { ($0.start, $0.id) < ($1.start, $1.id) }
    }

    private static func decode<Value: Decodable>(_ data: Data) throws -> [Value] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            guard let date = Date(timestamp: text) else {
                throw DecodingError.dataCorruptedError(
                    in: container, debugDescription: "\(text) is not an ISO 8601 timestamp")
            }
            return date
        }
        return try decoder.decode([Value].self, from: data)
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

extension Date {
    /// Reads an ISO 8601 timestamp, with or without fractions of a second.
    init?(timestamp text: String) {
        let withFraction = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        guard let date = (try? withFraction.parse(text)) ?? (try? Date.ISO8601FormatStyle().parse(text))
        else { return nil }
        self = date.roundedToMillisecond
    }

    /// Times are kept with millisecond precision, as in the old app's files.
    var roundedToMillisecond: Date {
        Date(timeIntervalSince1970: (timeIntervalSince1970 * 1000).rounded() / 1000)
    }
}
