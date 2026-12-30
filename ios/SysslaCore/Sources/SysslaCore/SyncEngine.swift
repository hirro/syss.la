import Foundation

/// What a device remembers from the last sync.
public struct SyncMemory: Codable, Equatable, Sendable {
    /// The records as they were on GitHub.
    var base = Records()
    var head: String?
    /// File contents by blob id, so that only changed files are downloaded.
    var blobs: [String: Data] = [:]

    public init() {}
}

public struct SyncResult: Sendable {
    public var records: Records
    public var memory: SyncMemory
    /// Older copies of entries that were stored twice and are now removed from the repository.
    public var duplicates: [TimeEntry]
}

public struct SyncEngine: Sendable {
    private let repository: GitHubRepository
    private static let attempts = 3
    private static let parallelDownloads = 6

    public init(repository: GitHubRepository) {
        self.repository = repository
    }

    /// Merges `records` with the repository and writes the result there.
    public func sync(_ records: Records, memory: SyncMemory) async throws -> SyncResult {
        let branch = try await repository.info().defaultBranch
        for _ in 0..<Self.attempts {
            do {
                return try await attempt(records, memory: memory, branch: branch)
            } catch SyncError.conflict {
                continue  // Someone else pushed. Fetch their change and merge again.
            }
        }
        throw SyncError.conflict
    }

    private func attempt(
        _ records: Records, memory: SyncMemory, branch: String
    ) async throws -> SyncResult {
        guard let head = try await headCreatingIfNeeded(branch) else { throw SyncError.unexpectedResponse }
        if head == memory.head, records == memory.base {
            return SyncResult(records: records, memory: memory, duplicates: [])
        }

        let tree = try await repository.tree(at: head)
        guard !tree.truncated else { throw SyncError.tooManyFiles }
        let items = tree.tree.filter { $0.type == "blob" && StorageLayout.isDataFile($0.path) }
        let blobs = try await download(Set(items.map(\.sha)), known: memory.blobs)

        let files = Dictionary(uniqueKeysWithValues: items.map { ($0.path, blobs[$0.sha]!) })
        let snapshot = try StorageLayout.read(files)
        let merged = Records.merged(base: memory.base, local: records, remote: snapshot.records)
        let changes = try StorageLayout.changes(from: snapshot, to: merged)

        var newMemory = SyncMemory()
        newMemory.base = merged
        newMemory.blobs = blobs
        newMemory.head =
            changes.isEmpty
            ? head
            : try await repository.commit(
                changes, message: Self.message(for: changes), branch: branch, parent: head,
                baseTree: tree.sha)
        return SyncResult(records: merged, memory: newMemory, duplicates: snapshot.duplicates)
    }

    private func headCreatingIfNeeded(_ branch: String) async throws -> String? {
        if let head = try await repository.head(of: branch) { return head }
        try await repository.createFirstFile(
            path: StorageLayout.customersPath, contents: StorageJSON.encode([Customer]()),
            message: "Set up syss.la")
        return try await repository.head(of: branch)
    }

    private func download(_ shas: Set<String>, known: [String: Data]) async throws -> [String: Data] {
        var blobs = known.filter { shas.contains($0.key) }
        var missing = shas.filter { blobs[$0] == nil }.makeIterator()
        try await withThrowingTaskGroup(of: (String, Data).self) { group in
            func addNext() {
                guard let sha = missing.next() else { return }
                group.addTask { (sha, try await repository.blob(sha)) }
            }
            for _ in 0..<Self.parallelDownloads { addNext() }
            while let (sha, data) = try await group.next() {
                blobs[sha] = data
                addNext()
            }
        }
        return blobs
    }

    private static func message(for changes: [String: Data?]) -> String {
        let names = changes.keys.sorted().map { path in
            path.split(separator: "/").last!.replacing(".json", with: "")
        }
        return names.count <= 3
            ? "Update \(names.joined(separator: ", "))" : "Update \(names.count) files"
    }
}
