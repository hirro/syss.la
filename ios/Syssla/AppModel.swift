import Foundation
import Observation
import SysslaCore

/// Holds the app's data, saves every change to the device and keeps GitHub up to date.
@MainActor @Observable
final class AppModel {
    enum SyncStatus: Equatable {
        case idle
        case syncing
        case failed(String)
    }

    private(set) var state: AppState
    private(set) var syncStatus = SyncStatus.idle
    /// A message that needs the user's attention.
    var notice: String?
    var isShowingNotice: Bool {
        get { notice != nil }
        set { if !newValue { notice = nil } }
    }

    private let file: URL?
    private var syncAgain = false

    /// Without a file, nothing is saved or synced.
    init(state: AppState, file: URL?) {
        self.state = state
        self.file = file
    }

    static func forLaunch() -> AppModel {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "demoData") {
            return AppModel(state: .demo, file: nil)
        }
        #endif

        let file = URL.applicationSupportDirectory.appending(path: "syssla.json")
        guard FileManager.default.fileExists(atPath: file.path) else {
            return AppModel(state: AppState(), file: file)
        }
        do {
            let state = try StorageJSON.decode(AppState.self, from: Data(contentsOf: file))
            return AppModel(state: state, file: file)
        } catch {
            // Work in memory only, so that the unreadable file is not overwritten.
            let model = AppModel(state: AppState(), file: nil)
            model.notice =
                "The data on this iPhone can't be read, so nothing will be saved. \(error.localizedDescription)"
            return model
        }
    }

    /// Changes the data, saves it and syncs.
    func update(_ change: (inout AppState) -> Void) {
        change(&state)
        save()
        syncSoon()
    }

    private func save() {
        guard let file else { return }
        do {
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try StorageJSON.encode(state).write(to: file, options: .atomic)
        } catch {
            notice = "Your last change could not be saved. \(error.localizedDescription)"
        }
    }

    // MARK: Sync

    /// Checks the repository and the token before storing them. Returns a warning, if any.
    func connect(repository name: String, token: String) async throws -> String? {
        guard let repository = GitHubRepository(name: name, token: token) else {
            throw ConnectionError.invalidName
        }
        let info = try await repository.info()
        try Keychain.setToken(token)
        state.connect(to: name)
        save()
        syncSoon()
        return info.isPrivate
            ? nil : "This repository is public. Anyone can see your customers, rates and hours."
    }

    func syncSoon() {
        Task { await sync() }
    }

    func sync() async {
        guard file != nil, let name = state.repository else { return }
        guard syncStatus != .syncing else {
            syncAgain = true
            return
        }
        guard let token = Keychain.token(), let repository = GitHubRepository(name: name, token: token)
        else {
            syncStatus = .failed("Enter your GitHub token in Settings.")
            return
        }

        syncStatus = .syncing
        repeat {
            syncAgain = false
            let start = state
            do {
                let result = try await start.sync(with: repository)
                state.apply(result, startedFrom: start, at: .now)
                save()
                report(result.duplicates)
            } catch {
                syncStatus = .failed(error.localizedDescription)
                return
            }
        } while syncAgain
        syncStatus = .idle
    }

    private func report(_ duplicates: [TimeEntry]) {
        guard !duplicates.isEmpty else { return }
        let days = duplicates.map { $0.start.formatted(date: .abbreviated, time: .shortened) }
        notice = """
            \(duplicates.count) entries were stored twice with different start times. The later one was \
            kept and the older copy removed: \(days.joined(separator: ", ")). \
            Your repository's history still has them.
            """
    }
}

enum ConnectionError: LocalizedError {
    case invalidName

    var errorDescription: String? { "Write the repository as owner/name, for example jim/hours." }
}

#if DEBUG
extension AppState {
    /// Sample data for previews and screenshots. Launch with `-demoData YES`.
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
