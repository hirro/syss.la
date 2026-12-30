import Foundation

/// Everything the app keeps on the device.
public struct AppState: Codable, Equatable, Sendable {
    public var records = Records()
    public var activeTimer: ActiveTimer?
    /// The data repository as "owner/name", or nil when not connected.
    public var repository: String?
    public var lastSync: Date?
    var memory = SyncMemory()

    public init(records: Records = Records()) {
        self.records = records
    }

    public var activeCustomers: [Customer] {
        records.customers.filter { !$0.isArchived }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    public func activeProjects(of customerId: String) -> [Project] {
        records.projects.filter { $0.customerId == customerId && !$0.isArchived }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    // MARK: Timer

    /// Starts a timer. One that is already running is stopped and saved first.
    public mutating func startTimer(
        customerId: String, projectId: String?, note: String?, at now: Date
    ) {
        stopTimer(at: now)
        activeTimer = ActiveTimer(customerId: customerId, projectId: projectId, start: now, note: note)
    }

    public mutating func stopTimer(at now: Date) {
        guard let timer = activeTimer else { return }
        records.entries.append(timer.stopped(at: now))
        activeTimer = nil
    }

    // MARK: Sync

    /// Connects a repository. What the device remembers about another one no longer applies.
    public mutating func connect(to repository: String) {
        guard repository != self.repository else { return }
        self.repository = repository
        memory = SyncMemory()
        lastSync = nil
    }

    public func sync(with repository: GitHubRepository) async throws -> SyncResult {
        try await SyncEngine(repository: repository).sync(records, memory: memory)
    }

    /// Takes in the result of a sync that started from `synced`, keeping changes that were made
    /// while it ran.
    public mutating func apply(_ result: SyncResult, startedFrom synced: AppState, at now: Date) {
        guard repository == synced.repository else { return }
        records = Records.merged(base: synced.records, local: records, remote: result.records)
        memory = result.memory
        lastSync = now
    }

    /// Whether the device has changes that are not on GitHub yet.
    public var hasUnsyncedChanges: Bool { records != memory.base }
}
