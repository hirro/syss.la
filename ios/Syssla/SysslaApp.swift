import SwiftUI
import SysslaCore

@main
struct SysslaApp: App {
    @State private var model: AppModel
    @State private var amounts: AmountLock
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let model = AppModel.forLaunch()
        _model = State(initialValue: model)
        StopTimerIntent.stop = {
            model.stopTimer()
            await model.showOnLockScreen()
        }
        _amounts = State(
            initialValue: AmountLock {
                #if DEBUG
                // The simulator in CI can't answer Face ID, and the amounts there are made up.
                if UserDefaults.standard.bool(forKey: "demoData") { return true }
                #endif
                switch await DeviceOwner.confirm() {
                case .confirmed: return true
                case .cancelled: return false
                case .unavailable(let reason):
                    model.notice = reason
                    return false
                }
            })
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(amounts)
                .preferredColorScheme(.dark)
                .task { await model.followChanges() }
                .task { await model.followBackups() }
                .task { await model.showOnLockScreen() }
                .onChange(of: scenePhase) {
                    switch scenePhase {
                    case .background: amounts.lock()
                    case .inactive: amounts.lockUnlessAsking()
                    default: break
                    }
                }
        }
    }
}

enum MainTab: String {
    case timer, calendar, billing
}

struct RootView: View {
    static let tabSetting = "selectedTab"

    @AppStorage(tabSetting) private var tab = MainTab.timer
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        TabView(selection: $tab) {
            Tab("Timer", systemImage: "timer", value: MainTab.timer) { TimerScreen() }
            Tab("Calendar", systemImage: "calendar", value: MainTab.calendar) { CalendarScreen() }
            Tab("Billing", systemImage: "doc.text", value: MainTab.billing) { BillingScreen() }
        }
        .tint(Theme.accent)
        .foregroundStyle(Theme.text)
        .alert("syss.la", isPresented: $model.isShowingNotice, presenting: model.notice) { _ in
            Button("OK") {}
        } message: {
            Text($0)
        }
        #if DEBUG
        .modifier(DemoScreen())
        #endif
    }
}
