import SwiftUI

@main
struct SysslaApp: App {
    @State private var model = AppModel.forLaunch()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .onChange(of: scenePhase, initial: true) {
                    if scenePhase == .active { model.syncSoon() }
                }
        }
    }
}

struct RootView: View {
    @AppStorage("selectedTab") private var selectedTab = "timer"
    @Environment(AppModel.self) private var model

    private var syncFailed: Bool {
        if case .failed = model.syncStatus { true } else { false }
    }

    var body: some View {
        @Bindable var model = model
        TabView(selection: $selectedTab) {
            Tab("Timer", systemImage: "timer", value: "timer") { TimerScreen() }
            Tab("Report", systemImage: "chart.bar", value: "report") { ReportScreen() }
            Tab("Customers", systemImage: "person.2", value: "customers") { CustomersScreen() }
            Tab("Settings", systemImage: "gearshape", value: "settings") { SettingsScreen() }
                .badge(syncFailed ? Text("!") : nil)
        }
        .alert("syss.la", isPresented: $model.isShowingNotice, presenting: model.notice) { _ in
            Button("OK") {}
        } message: {
            Text($0)
        }
    }
}
