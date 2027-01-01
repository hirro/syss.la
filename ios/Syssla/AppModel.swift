import CoreData
import Observation
import SysslaCore

/// Holds the app's data, saves every change and shows what iCloud brings in.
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
    /// Whether this run of the app syncs, which the setting may no longer say.
    let syncs: Bool
    private let lockScreen = LockScreenTimer()

    init(store: Store?, syncs: Bool = false) {
        self.store = store
        self.syncs = syncs
    }

    /// Whether the data syncs through iCloud. A change is used the next time the app starts.
    static let syncSetting = "syncsWithICloud"
    /// When iCloud last received something, in seconds since 1970.
    static let lastBackupSetting = "lastBackup"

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
        if UserDefaults.standard.bool(forKey: "prepareICloud") {
            // Without a store of its own, because only one can sync at a time.
            let model = AppModel(store: nil)
            Task { model.notice = await CloudSchema.prepare() }
            return model
        }
        #endif

        do {
            let syncs = UserDefaults.standard.object(forKey: syncSetting) as? Bool ?? true
            let store = try openStore(syncs: syncs)
            let model = AppModel(store: store, syncs: syncs)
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

    /// Development and released versions sync with different iCloud environments. A database remembers
    /// what it has uploaded, so each kind needs its own: otherwise nothing old reaches the other one.
    private static func openStore(syncs: Bool) throws -> Store {
        let development = URL.applicationSupportDirectory.appending(path: "syssla.store")
        #if DEBUG
        return try Store(url: development, syncsWithICloud: syncs)
        #else
        let store = try Store(
            url: .applicationSupportDirectory.appending(path: "hours.store"), syncsWithICloud: syncs)
        // The first released version replaces a development version and takes over its data.
        let settings = UserDefaults.standard
        let isTakenOver = "tookOverDevelopmentData"
        if !settings.bool(forKey: isTakenOver) {
            if FileManager.default.fileExists(atPath: development.path(percentEncoded: false)) {
                try store.copy(from: Store(url: development))
                settings.removeObject(forKey: lastBackupSetting)
            }
            settings.set(true, forKey: isTakenOver)
        }
        return store
        #endif
    }

    /// Reloads the data whenever the database changes, which is also how changes from iCloud arrive.
    func followChanges() async {
        let changes = NotificationCenter.default.notifications(named: .NSPersistentStoreRemoteChange)
        for await _ in changes.map({ _ in () }) {
            // Changes that could not be saved must not be replaced.
            guard let store, store.contains(state) else { continue }
            if let new = try? store.load(), new != state {
                state = new
                await showOnLockScreen()
            }
        }
    }

    /// Remembers when iCloud last received something.
    func followBackups() async {
        let events = NotificationCenter.default.notifications(
            named: NSPersistentCloudKitContainer.eventChangedNotification)
        let backups = events.compactMap { notification -> Date? in
            let key = NSPersistentCloudKitContainer.eventNotificationUserInfoKey
            guard let event = notification.userInfo?[key] as? NSPersistentCloudKitContainer.Event,
                event.type == .export, event.succeeded
            else { return nil }
            return event.endDate
        }
        for await date in backups {
            UserDefaults.standard.set(date.timeIntervalSince1970, forKey: Self.lastBackupSetting)
        }
    }

    func showOnLockScreen() async {
        await lockScreen.show(state, now: .now)
    }

    // MARK: Changes

    /// Changes the data and saves it.
    func update(_ change: (inout AppState) -> Void) {
        change(&state)
        do {
            try store?.save(state)
        } catch {
            notice = "Your last change could not be saved. \(error.localizedDescription)"
        }
        Task { await showOnLockScreen() }
    }

    /// Starts a timer. One that is already running is saved first.
    func start(_ work: Work) {
        update {
            $0.startTimer(customerId: work.customerId, projectId: work.projectId, note: nil, at: .now)
        }
    }

    func stopTimer() {
        update { $0.stopTimer(at: .now) }
    }
}
