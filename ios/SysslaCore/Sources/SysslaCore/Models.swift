import Foundation

/// Something with a stable id. Decoded from the old app's files in the format of shared/README.md.
public protocol Record: Decodable, Equatable, Identifiable, Sendable where ID == String {}

public struct Customer: Record {
    public var id: String
    public var name: String
    public var archived: Bool?
    /// Hourly rate excluding VAT.
    public var rate: Double?
    public var currency: String?
    /// Percent, for example 25.
    public var vat: Double?
    public var invoiceRef: String?
    public var costPlace: String?
    public var billingAddress: String?
    public var notes: String?

    public init(
        id: String = UUID().uuidString.lowercased(), name: String, archived: Bool? = nil,
        rate: Double? = nil, currency: String? = Customer.defaultCurrency, vat: Double? = 25,
        invoiceRef: String? = nil, costPlace: String? = nil, billingAddress: String? = nil,
        notes: String? = nil
    ) {
        self.id = id
        self.name = name
        self.archived = archived
        self.rate = rate
        self.currency = currency
        self.vat = vat
        self.invoiceRef = invoiceRef
        self.costPlace = costPlace
        self.billingAddress = billingAddress
        self.notes = notes
    }

    public static let defaultCurrency = "SEK"
    public var isArchived: Bool { archived ?? false }
    public var currencyCode: String { currency ?? Self.defaultCurrency }
}

public struct Project: Record {
    public var id: String
    public var customerId: String
    public var name: String
    public var archived: Bool?
    public var code: String?
    public var notes: String?

    public init(
        id: String = UUID().uuidString.lowercased(), customerId: String, name: String,
        archived: Bool? = nil, code: String? = nil, notes: String? = nil
    ) {
        self.id = id
        self.customerId = customerId
        self.name = name
        self.archived = archived
        self.code = code
        self.notes = notes
    }

    public var isArchived: Bool { archived ?? false }
}

public struct TimeEntry: Record {
    public var id: String
    public var customerId: String
    public var projectId: String?
    public var start: Date
    public var end: Date?
    public var durationMinutes: Int?
    public var note: String?

    /// Creates an entry whose duration is the time from start to end.
    public init(
        id: String = UUID().uuidString.lowercased(), customerId: String, projectId: String? = nil,
        start: Date, end: Date, note: String? = nil
    ) {
        self.id = id
        self.customerId = customerId
        self.projectId = projectId
        self.start = start.roundedToMillisecond
        self.end = end.roundedToMillisecond
        self.durationMinutes = Self.minutes(from: start, to: end)
        self.note = note
    }

    /// The time to bill.
    public var billableMinutes: Int {
        durationMinutes ?? end.map { Self.minutes(from: start, to: $0) } ?? 0
    }

    /// Changes the times. A stored duration that differs from end minus start, such as one
    /// with a pause taken out, is only replaced when the times really change.
    public mutating func setTimes(start: Date, end: Date) {
        let start = start.roundedToMillisecond
        let end = end.roundedToMillisecond
        guard start != self.start || end != self.end else { return }
        self.start = start
        self.end = end
        durationMinutes = Self.minutes(from: start, to: end)
    }

    static func minutes(from start: Date, to end: Date) -> Int {
        max(0, Int((end.timeIntervalSince(start) / 60).rounded()))
    }
}

/// The timer that is running on this device. It becomes a time entry when stopped.
public struct ActiveTimer: Equatable, Sendable {
    public var customerId: String
    public var projectId: String?
    public var start: Date
    public var note: String?

    public init(customerId: String, projectId: String? = nil, start: Date, note: String? = nil) {
        self.customerId = customerId
        self.projectId = projectId
        self.start = start.roundedToMillisecond
        self.note = note
    }

    public func stopped(at end: Date) -> TimeEntry {
        TimeEntry(
            customerId: customerId, projectId: projectId, start: start, end: max(start, end), note: note)
    }
}

/// The customers, projects and hours.
public struct Records: Equatable, Sendable {
    public var customers: [Customer]
    public var projects: [Project]
    public var entries: [TimeEntry]

    public init(customers: [Customer] = [], projects: [Project] = [], entries: [TimeEntry] = []) {
        self.customers = customers
        self.projects = projects
        self.entries = entries
    }

    /// Adds the records that are not here yet. A record that is already here is left as it is, so
    /// importing twice never undoes an edit. Returns the number of entries that were added.
    public mutating func addMissing(from other: Records) -> Int {
        customers.addMissing(from: other.customers)
        projects.addMissing(from: other.projects)
        let before = entries.count
        entries.addMissing(from: other.entries)
        return entries.count - before
    }
}

extension Array where Element: Record {
    /// Replaces the record with the same id, or adds it.
    public mutating func upsert(_ record: Element) {
        if let index = firstIndex(where: { $0.id == record.id }) {
            self[index] = record
        } else {
            append(record)
        }
    }

    fileprivate mutating func addMissing(from other: [Element]) {
        let known = byID
        append(contentsOf: other.filter { known[$0.id] == nil })
    }

    var byID: [String: Element] {
        Dictionary(map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
    }
}
