// SwiftData only exists on Apple's platforms. The rest of the package also builds on Linux.
#if canImport(SwiftData)
import Foundation
import SwiftData

/// Keeps the app's data in a database on the device.
///
/// The models follow the rules for syncing through iCloud, so that it can be turned on without
/// converting the database: every property has a default value and none is marked unique.
@MainActor
public final class Store {
    private let context: ModelContext
    /// The state as it is in the database.
    private var saved = AppState()

    /// Opens or creates the database. Without a URL it only exists in memory.
    public init(url: URL?) throws {
        let configuration: ModelConfiguration
        if let url {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            configuration = ModelConfiguration(url: url, cloudKitDatabase: .none)
        } else {
            configuration = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        }
        let container = try ModelContainer(
            for: StoredCustomer.self, StoredProject.self, StoredEntry.self, StoredTimer.self,
            configurations: configuration)
        context = ModelContext(container)
        context.autosaveEnabled = false
    }

    public func load() throws -> AppState {
        saved = AppState(
            records: Records(
                customers: try context.fetch(FetchDescriptor<StoredCustomer>()).map(\.value),
                projects: try context.fetch(FetchDescriptor<StoredProject>()).map(\.value),
                entries: try context.fetch(FetchDescriptor<StoredEntry>()).map(\.value)),
            activeTimer: try context.fetch(FetchDescriptor<StoredTimer>()).first?.value)
        return saved
    }

    /// Writes what differs from the last load or save, all of it or nothing.
    public func save(_ state: AppState) throws {
        do {
            try update(StoredCustomer.self, from: saved.records.customers, to: state.records.customers)
            try update(StoredProject.self, from: saved.records.projects, to: state.records.projects)
            try update(StoredEntry.self, from: saved.records.entries, to: state.records.entries)
            if state.activeTimer != saved.activeTimer {
                for timer in try context.fetch(FetchDescriptor<StoredTimer>()) { context.delete(timer) }
                if let timer = state.activeTimer { context.insert(StoredTimer(timer)) }
            }
            try context.save()
            saved = state
        } catch {
            context.rollback()
            throw error
        }
    }

    private func update<Model: StoredRecord>(
        _ type: Model.Type, from old: [Model.Value], to new: [Model.Value]
    ) throws {
        guard old != new else { return }
        let (oldByID, newByID) = (old.byID, new.byID)
        var stored: [String: Model] = [:]
        for model in try context.fetch(FetchDescriptor<Model>()) { stored[model.recordID] = model }

        for (id, value) in newByID where oldByID[id] != value {
            if let model = stored[id] {
                model.update(from: value)
            } else {
                context.insert(Model(value))
            }
        }
        for id in oldByID.keys where newByID[id] == nil {
            if let model = stored[id] { context.delete(model) }
        }
    }
}

protocol StoredRecord: PersistentModel {
    associatedtype Value: Record
    var recordID: String { get }
    var value: Value { get }
    init(_ value: Value)
    func update(from value: Value)
}

@Model
final class StoredCustomer: StoredRecord {
    var recordID = ""
    var name = ""
    var archived: Bool?
    var rate: Double?
    var currency: String?
    var vat: Double?
    var invoiceRef: String?
    var costPlace: String?
    var billingAddress: String?
    var notes: String?

    init(_ value: Customer) {
        recordID = value.id
        update(from: value)
    }

    func update(from value: Customer) {
        name = value.name
        archived = value.archived
        rate = value.rate
        currency = value.currency
        vat = value.vat
        invoiceRef = value.invoiceRef
        costPlace = value.costPlace
        billingAddress = value.billingAddress
        notes = value.notes
    }

    var value: Customer {
        Customer(
            id: recordID, name: name, archived: archived, rate: rate, currency: currency, vat: vat,
            invoiceRef: invoiceRef, costPlace: costPlace, billingAddress: billingAddress, notes: notes)
    }
}

@Model
final class StoredProject: StoredRecord {
    var recordID = ""
    var customerID = ""
    var name = ""
    var archived: Bool?
    var code: String?
    var notes: String?

    init(_ value: Project) {
        recordID = value.id
        update(from: value)
    }

    func update(from value: Project) {
        customerID = value.customerId
        name = value.name
        archived = value.archived
        code = value.code
        notes = value.notes
    }

    var value: Project {
        Project(
            id: recordID, customerId: customerID, name: name, archived: archived, code: code, notes: notes)
    }
}

@Model
final class StoredEntry: StoredRecord {
    var recordID = ""
    var customerID = ""
    var projectID: String?
    var start = Date.distantPast
    var end: Date?
    var durationMinutes: Int?
    var note: String?

    init(_ value: TimeEntry) {
        recordID = value.id
        update(from: value)
    }

    func update(from value: TimeEntry) {
        customerID = value.customerId
        projectID = value.projectId
        start = value.start
        end = value.end
        durationMinutes = value.durationMinutes
        note = value.note
    }

    var value: TimeEntry {
        // The initializer needs an end and works out the duration, so set the stored values after it.
        var entry = TimeEntry(
            id: recordID, customerId: customerID, projectId: projectID, start: start, end: start,
            note: note)
        entry.end = end
        entry.durationMinutes = durationMinutes
        return entry
    }
}

@Model
final class StoredTimer {
    var customerID = ""
    var projectID: String?
    var start = Date.distantPast
    var note: String?

    init(_ value: ActiveTimer) {
        customerID = value.customerId
        projectID = value.projectId
        start = value.start
        note = value.note
    }

    var value: ActiveTimer {
        ActiveTimer(customerId: customerID, projectId: projectID, start: start, note: note)
    }
}
#endif
