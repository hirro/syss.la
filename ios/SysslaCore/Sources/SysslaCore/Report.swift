import Foundation

/// Billable hours per customer for a period, such as a month.
public struct Report: Equatable, Sendable {
    public struct ProjectLine: Equatable, Identifiable, Sendable {
        /// Nil for time without a project.
        public var projectId: String?
        public var name: String?
        public var minutes: Int
        public var id: String { projectId ?? "" }
    }

    public struct CustomerLine: Equatable, Identifiable, Sendable {
        public var customerId: String
        /// Nil when the customer is missing from the data.
        public var name: String?
        public var minutes: Int
        /// Excluding VAT. Nil when the customer has no rate, which means the time is not billable.
        public var amount: Double?
        public var currency: String
        public var projects: [ProjectLine]
        public var id: String { customerId }
    }

    public struct Total: Equatable, Identifiable, Sendable {
        public var currency: String
        public var amount: Double
        public var id: String { currency }
    }

    public var customers: [CustomerLine]
    public var totalMinutes: Int
    public var billableMinutes: Int { customers.filter { $0.amount != nil }.reduce(0) { $0 + $1.minutes } }
    /// One total per currency, excluding VAT.
    public var totals: [Total]

    /// Counts the entries that started in `period`.
    public init(records: Records, period: DateInterval) {
        // DateInterval.contains would include the first moment of the next period.
        let entries = records.entries.filter { $0.start >= period.start && $0.start < period.end }
        let customersByID = records.customers.byID
        let projectsByID = records.projects.byID

        customers = Dictionary(grouping: entries, by: \.customerId).map { id, entries in
            let customer = customersByID[id]
            let minutes = entries.totalMinutes
            let projects = Dictionary(grouping: entries, by: \.projectId).map { id, entries in
                ProjectLine(
                    projectId: id, name: id.flatMap { projectsByID[$0]?.name },
                    minutes: entries.totalMinutes)
            }
            return CustomerLine(
                customerId: id, name: customer?.name, minutes: minutes,
                amount: customer?.billableRate.map { Self.amount(minutes: minutes, rate: $0) },
                currency: customer?.currencyCode ?? Customer.defaultCurrency,
                projects: projects.sorted { ($0.name ?? "", $0.id) < ($1.name ?? "", $1.id) })
        }
        .sorted { ($0.name ?? "", $0.id) < ($1.name ?? "", $1.id) }

        totalMinutes = entries.totalMinutes
        totals = Dictionary(grouping: customers.filter { $0.amount != nil }, by: \.currency)
            .map { Total(currency: $0, amount: $1.reduce(0) { $0 + ($1.amount ?? 0) }) }
            .sorted { $0.currency < $1.currency }
    }

    static func amount(minutes: Int, rate: Double) -> Double {
        (Double(minutes) * rate / 60 * 100).rounded() / 100
    }
}

extension Sequence where Element == TimeEntry {
    public var totalMinutes: Int { reduce(0) { $0 + $1.billableMinutes } }
}
