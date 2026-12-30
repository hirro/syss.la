import Foundation
import Observation
import SysslaCore

/// Holds the app's data and saves every change to the device.
@MainActor @Observable
final class AppModel {
    private(set) var state = AppState()
    /// A message that needs the user's attention.
    var notice: String?
    var isShowingNotice: Bool {
        get { notice != nil }
        set { if !newValue { notice = nil } }
    }

    /// Nil when nothing can be saved.
    private let store: Store?

    init(store: Store?) {
        self.store = store
    }

    static func forLaunch() -> AppModel {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "demoData") {
            // Goes through a real database, so that the screenshots in CI also exercise it.
            do {
                let store = try Store(url: nil)
                try store.save(.demo)
                let model = AppModel(store: store)
                model.state = try store.load()
                return model
            } catch {
                fatalError("The sample data can't be stored: \(error)")
            }
        }
        #endif

        do {
            let store = try Store(url: .applicationSupportDirectory.appending(path: "syssla.store"))
            let model = AppModel(store: store)
            model.state = try store.load()
            return model
        } catch {
            // Work in memory only, so that the unreadable database is left alone.
            let model = AppModel(store: nil)
            model.notice =
                "The data on this iPhone can't be read, so nothing will be saved. \(error.localizedDescription)"
            return model
        }
    }

    /// Changes the data and saves it.
    func update(_ change: (inout AppState) -> Void) {
        change(&state)
        do {
            try store?.save(state)
        } catch {
            notice = "Your last change could not be saved. \(error.localizedDescription)"
        }
    }

    /// Copies the old app's data from GitHub. Neither the repository nor the token is kept.
    func importHours(from name: String, token: String) async throws {
        guard let repository = GitHubRepository(name: name, token: token) else {
            throw ImportError.invalidName
        }
        let hours = try await HoursImport(from: repository)
        var added = 0
        update { added = $0.records.addMissing(from: hours.records) }
        guard !isShowingNotice else { return }  // Saving failed.

        var message = "\(added) of \(hours.records.entries.count) entries were added."
        if !hours.duplicates.isEmpty {
            let days = hours.duplicates.map { $0.start.formatted(date: .abbreviated, time: .shortened) }
            message += """
                 The old app had stored \(days.count) of them twice with different start times. The later \
                one was used and these were left out: \(days.joined(separator: ", ")).
                """
        }
        notice = message
    }
}

#if DEBUG
extension AppState {
    /// Sample data for screenshots. Launch with `-demoData YES`.
    static var demo: AppState {
        let acme = Customer(id: "acme", name: "Acme Corp", rate: 950)
        let nordwind = Customer(id: "nordwind", name: "Nordwind GmbH", rate: 87.5, currency: "EUR", vat: 0)
        let shop = Project(id: "shop", customerId: "acme", name: "Web shop")
        let today = Calendar.current.startOfDay(for: .now)
        func entry(_ daysAgo: Int, _ hour: Double, _ hours: Double, _ customer: Customer, _ note: String?)
            -> TimeEntry
        {
            let start = today.addingTimeInterval((Double(-daysAgo) * 24 + hour) * 3600)
            return TimeEntry(
                customerId: customer.id, projectId: customer.id == "acme" ? shop.id : nil, start: start,
                end: start.addingTimeInterval(hours * 3600), note: note)
        }
        var state = AppState(
            records: Records(
                customers: [acme, nordwind], projects: [shop],
                entries: [
                    entry(1, 8, 3.5, acme, "Checkout page"), entry(1, 13, 4, acme, nil),
                    entry(2, 9, 6.25, nordwind, "Workshop"),
                ]))
        state.startTimer(
            customerId: acme.id, projectId: shop.id, note: "Payment errors",
            at: .now.addingTimeInterval(-4000))
        return state
    }
}
#endif
