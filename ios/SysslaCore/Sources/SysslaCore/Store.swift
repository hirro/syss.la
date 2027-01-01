// SwiftData only exists on Apple's platforms. The rest of the package also builds on Linux.
#if canImport(SwiftData)
import Foundation
import SwiftData

/// Keeps the app's data in a database on the device, and syncs it through the user's private iCloud.
///
/// iCloud needs every property of the models to have a default value, and none to be unique.
@MainActor
public final class Store {
    private let container: ModelContainer
    /// The state as it was last loaded or saved.
    private var saved = AppState()

    /// Opens or creates the database. Without a URL it only exists in memory and is not synced.
    ///
    /// Syncing uses the iCloud container in the app's entitlements. Without one, or when the user
    /// is not signed in to iCloud, the data just stays on the device.
    public init(url: URL?, syncsWithICloud: Bool = false) throws {
        let configuration: ModelConfiguration
        if let url {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            configuration = ModelConfiguration(
                url: url, cloudKitDatabase: syncsWithICloud ? .automatic : .none)
        } else {
            configuration = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        }
        container = try ModelContainer(
            for: StoredCustomer.self, StoredProject.self, StoredEntry.self, StoredTimer.self,
            configurations: configuration)
    }

    /// A new context every time, so that it sees what iCloud changed.
    private func newContext() -> ModelContext {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    public func load() throws -> AppState {
        let context = newContext()
        saved = AppState(
            records: Records(
                customers: try context.fetch(FetchDescriptor<StoredCustomer>()).map(\.value).sorted { $0.id < $1.id },
                projects: try context.fetch(FetchDescriptor<StoredProject>()).map(\.value).sorted { $0.id < $1.id },
                entries: try context.fetch(FetchDescriptor<StoredEntry>()).map(\.value).sorted { $0.id < $1.id }),
            // Two devices can each have started one. The older one shows up when this one is stopped.
            activeTimer: try context.fetch(FetchDescriptor<StoredTimer>()).map(\.value)
                .max { $0.start < $1.start })
        return saved
    }

    /// Writes what differs from the last load or save, all of it or nothing.
    public func save(_ state: AppState) throws {
        let context = newContext()
        try update(
            StoredCustomer.self, in: context, from: saved.records.customers, to: state.records.customers)
        try update(
            StoredProject.self, in: context, from: saved.records.projects, to: state.records.projects)
        try update(StoredEntry.self, in: context, from: saved.records.entries, to: state.records.entries)
        if state.activeTimer != saved.activeTimer {
            for timer in try context.fetch(FetchDescriptor<StoredTimer>())
            where timer.value == saved.activeTimer {
                context.delete(timer)
            }
            if let timer = state.activeTimer { context.insert(StoredTimer(timer)) }
        }
        try context.save()
        saved = state
    }

    /// Adds everything in another database, which is left as it is. Doing it twice changes nothing.
    public func copy(from other: Store) throws {
        let mine = try load()
        var state = try other.load()
        for customer in mine.records.customers where state.records.customers.byID[customer.id] == nil {
            state.records.customers.append(customer)
        }
        for project in mine.records.projects where state.records.projects.byID[project.id] == nil {
            state.records.projects.append(project)
        }
        for entry in mine.records.entries where state.records.entries.byID[entry.id] == nil {
            state.records.entries.append(entry)
        }
        state.activeTimer = state.activeTimer ?? mine.activeTimer
        try save(state)
    }

    /// Whether `state` has been saved.
    public func contains(_ state: AppState) -> Bool { state == saved }

    /// For tests.
    func addTimerFromAnotherDevice(_ timer: ActiveTimer) throws {
        let context = newContext()
        context.insert(StoredTimer(timer))
        try context.save()
    }

    private func update<Model: StoredRecord>(
        _ type: Model.Type, in context: ModelContext, from old: [Model.Value], to new: [Model.Value]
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
