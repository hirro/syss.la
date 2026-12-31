#if DEBUG
import SwiftUI
import SysslaCore

/// Sample data and screens for the screenshots in CI. Launch with `-demoData YES`.
extension AppState {
    static var demo: AppState {
        let calendar = Calendar.app
        let today = calendar.startOfDay(for: .now)
        func entry(_ daysAgo: Int, _ from: Double, _ to: Double, _ work: Work, _ note: String?) -> TimeEntry {
            let day = calendar.date(byAdding: .day, value: -daysAgo, to: today)!
            return TimeEntry(
                customerId: work.customerId, projectId: work.projectId,
                start: day.addingTimeInterval(from * 3600), end: day.addingTimeInterval(to * 3600),
                note: note)
        }
        let platform = Work(customerId: "northwind", projectId: "platform")
        let support = Work(customerId: "northwind", projectId: "support")
        let shop = Work(customerId: "fjallform", projectId: "shop")
        let admin = Work(customerId: "own", projectId: "admin")
        var state = AppState(
            records: Records(
                customers: [
                    Customer(id: "northwind", name: "Northwind", rate: 1100, invoiceRef: "A. Lind", costPlace: "4310"),
                    Customer(id: "fjallform", name: "Fjällform", rate: 950),
                    Customer(id: "own", name: "Own company"),
                ],
                projects: [
                    Project(id: "platform", customerId: "northwind", name: "Platform"),
                    Project(id: "support", customerId: "northwind", name: "Support"),
                    Project(id: "shop", customerId: "fjallform", name: "Web shop"),
                    Project(id: "admin", customerId: "own", name: "Admin"),
                ],
                entries: [
                    entry(0, 0.05, 0.1, platform, "API review"),
                    entry(1, 12.6, 16.7, shop, "Checkout"), entry(1, 8.2, 11.8, platform, "API review"),
                    entry(2, 16.25, 17, admin, "Bookkeeping"), entry(2, 12.75, 16.25, platform, "Login flow"),
                    entry(2, 8.1, 12, support, nil), entry(33, 8, 16, platform, "Planning"),
                    entry(65, 9, 15.5, shop, nil),
                ]))
        if UserDefaults.standard.string(forKey: "demoScreen") != "idle" {
            state.startTimer(
                customerId: platform.customerId, projectId: platform.projectId, note: nil,
                at: .now.addingTimeInterval(-6432))
        }
        return state
    }
}

/// Opens the screen named by `-demoScreen`, so that it can be photographed without tapping.
struct DemoScreen: ViewModifier {
    @Environment(AppModel.self) private var model
    @Environment(AmountLock.self) private var amounts
    @State private var isShown = false
    private let screen = UserDefaults.standard.string(forKey: "demoScreen")

    func body(content: Content) -> some View {
        content
            .task {
                switch screen {
                case "amounts": await amounts.unlock()
                case "settings", "customer", "entry", "choose": isShown = true
                default: break
                }
            }
            .sheet(isPresented: $isShown) {
                switch screen {
                case "settings": SettingsScreen()
                case "customer":
                    NavigationStack {
                        CustomerScreen(
                            customer: model.state.records.customers.first { $0.id == "northwind" }!)
                    }
                case "entry": EntryEditor(entry: model.state.records.entries.first { $0.note == "Checkout" })
                default: NavigationStack { WorkChooser { _ in } }
                }
            }
    }
}
#endif
