import Foundation

/// Everything the app keeps on the device.
public struct AppState: Equatable, Sendable {
    public var records = Records()
    public var activeTimer: ActiveTimer?

    public init(records: Records = Records(), activeTimer: ActiveTimer? = nil) {
        self.records = records
        self.activeTimer = activeTimer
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
}
