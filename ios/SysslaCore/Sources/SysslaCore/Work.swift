import Foundation

/// What time can be spent on: a customer, and one of its projects if it has any.
public struct Work: Hashable, Sendable {
    public var customerId: String
    public var projectId: String?

    public init(customerId: String, projectId: String? = nil) {
        self.customerId = customerId
        self.projectId = projectId
    }
}

extension TimeEntry {
    public var work: Work { Work(customerId: customerId, projectId: projectId) }
}

extension ActiveTimer {
    public var work: Work { Work(customerId: customerId, projectId: projectId) }
}

/// A day, or a month, with the entries that started in it.
public struct Period: Equatable, Identifiable, Sendable {
    public var start: Date
    /// Newest first.
    public var entries: [TimeEntry]
    public var id: Date { start }
}

extension AppState {
    /// For example "Northwind, Platform".
    public func name(of work: Work) -> String {
        let customer = records.customers.first { $0.id == work.customerId }?.name ?? "Unknown customer"
        guard let id = work.projectId else { return customer }
        return customer + ", " + (records.projects.first { $0.id == id }?.name ?? "Unknown project")
    }

    /// Whether a timer can be started for it.
    public func isActive(_ work: Work) -> Bool {
        activeCustomers.contains { $0.id == work.customerId }
            && (work.projectId == nil || activeProjects(of: work.customerId).contains { $0.id == work.projectId })
    }

    /// The latest things worked on, newest first, without repeats or anything archived.
    public func recentWork(limit: Int) -> [Work] {
        var found: [Work] = []
        for entry in records.entries.sorted(by: { $0.start > $1.start }) where !found.contains(entry.work) {
            if isActive(entry.work) { found.append(entry.work) }
            if found.count == limit { break }
        }
        return found
    }

    /// The entries by day or month, newest first.
    public func entries(by unit: Calendar.Component, in calendar: Calendar) -> [Period] {
        Dictionary(grouping: records.entries) { calendar.dateInterval(of: unit, for: $0.start)!.start }
            .map { Period(start: $0, entries: $1.sorted { $0.start > $1.start }) }
            .sorted { $0.start > $1.start }
    }

    /// Minutes on a day, with a running timer that started that day.
    public func minutes(on day: Date, in calendar: Calendar, now: Date) -> Int {
        let saved = records.entries.filter { calendar.isDate($0.start, inSameDayAs: day) }.totalMinutes
        guard let timer = activeTimer, calendar.isDate(timer.start, inSameDayAs: day) else { return saved }
        return saved + TimeEntry.minutes(from: timer.start, to: now)
    }

    /// A color number below `count` for each customer. Two customers only share one when there
    /// are more customers than colors.
    public func colorNumbers(count: Int) -> [String: Int] {
        var result: [String: Int] = [:]
        var free = Set(0..<count)
        for id in records.customers.map(\.id).sorted() {
            if free.isEmpty { free = Set(0..<count) }
            // The sum of the letters stays the same between launches, unlike a hash value.
            var number = id.utf8.reduce(0) { $0 + Int($1) } % count
            while !free.contains(number) { number = (number + 1) % count }
            free.remove(number)
            result[id] = number
        }
        return result
    }
}
