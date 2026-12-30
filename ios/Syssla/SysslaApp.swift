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
        _amounts = State(
            initialValue: AmountLock {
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
                .task { await model.followChanges() }
                .onChange(of: scenePhase) {
                    // Not when it becomes inactive, because asking for Face ID does that too.
                    if scenePhase == .background { amounts.lock() }
                }
        }
    }
}

struct RootView: View {
    @AppStorage("selectedTab") private var selectedTab = "timer"
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        TabView(selection: $selectedTab) {
            Tab("Timer", systemImage: "timer", value: "timer") { TimerScreen() }
            Tab("Report", systemImage: "chart.bar", value: "report") { ReportScreen() }
            Tab("Customers", systemImage: "person.2", value: "customers") { CustomersScreen() }
            Tab("Settings", systemImage: "gearshape", value: "settings") { SettingsScreen() }
        }
        .alert("syss.la", isPresented: $model.isShowingNotice, presenting: model.notice) { _ in
            Button("OK") {}
        } message: {
            Text($0)
        }
    }
}
