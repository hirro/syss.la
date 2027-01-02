#if DEBUG
import SwiftUI
import SysslaCore

/// Sample data and screens for the screenshots in CI. Launch with `-demoData YES`.
extension AppState {
    static var demo: AppState {
        let calendar = Calendar.app
        let screen = UserDefaults.standard.string(forKey: "demoScreen")
        let platform = Work(customerId: "northwind", projectId: "platform")
        let support = Work(customerId: "northwind", projectId: "support")
        let shop = Work(customerId: "fjallform", projectId: "shop")
        let admin = Work(customerId: "own", projectId: "admin")
        let timerStart = Date.now.addingTimeInterval(-6432)

        // What is done on each workday, from Monday, in hours since midnight.
        let week: [[(from: Double, to: Double, work: Work, note: String?)]] = [
            [(8, 12, platform, "Planning"), (12.75, 16.5, platform, "Login flow")],
            [(8.25, 11.75, platform, "API review"), (12.5, 16.5, shop, "Checkout")],
            [(8, 10, support, nil), (10.25, 12, platform, "Login flow"), (13, 16.75, shop, "Search")],
            [(8, 12, shop, "Checkout"), (12.75, 13.5, admin, "Bookkeeping"), (13.5, 17, platform, "API review")],
            [(8, 11.75, platform, "Testing"), (12.5, 15, support, nil), (15.25, 16, admin, "Invoices")],
        ]
        let today = calendar.startOfDay(for: .now)
        var entries: [TimeEntry] = []
        for daysAgo in 1...65 {
            let day = calendar.date(byAdding: .day, value: -daysAgo, to: today)!
            let weekday = (calendar.component(.weekday, from: day) + 5) % 7
            guard weekday < week.count else { continue }
            entries += week[weekday].map {
                TimeEntry(
                    customerId: $0.work.customerId, projectId: $0.work.projectId,
                    start: day.addingTimeInterval($0.from * 3600), end: day.addingTimeInterval($0.to * 3600),
                    note: $0.note)
            }
        }
        let earlier = timerStart.addingTimeInterval(-50 * 60)
        if earlier > today {
            entries.append(
                TimeEntry(
                    customerId: support.customerId, projectId: support.projectId, start: earlier,
                    end: timerStart.addingTimeInterval(-5 * 60)))
        }
        // Billing opens the newest month. Early in a month that is almost empty, so show the last one.
        if screen == "billing" || screen == "amounts" {
            let month = calendar.dateInterval(of: .month, for: today)!
            entries.removeAll { $0.start >= month.start }
        }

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
                entries: entries))
        if screen != "idle" {
            state.startTimer(
                customerId: platform.customerId, projectId: platform.projectId, note: nil,
                at: timerStart)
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
                case "entry":
                    EntryEditor(
                        entry: model.state.records.entries.filter { $0.note == "Checkout" }
                            .max { $0.start < $1.start })
                default: NavigationStack { WorkChooser { _ in } }
                }
            }
    }
}
#endif
