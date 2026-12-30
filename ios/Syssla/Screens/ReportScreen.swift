import SwiftUI
import SysslaCore

struct ReportScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(AmountLock.self) private var amounts
    @State private var month = Date.now

    var body: some View {
        let report = Report(
            records: model.state.records,
            period: Calendar.current.dateInterval(of: .month, for: month)!)
        NavigationStack {
            List {
                Section {
                    HStack {
                        Button("Previous month", systemImage: "chevron.left") { move(by: -1) }
                        Spacer()
                        Text(month, format: .dateTime.month(.wide).year()).font(.headline)
                        Spacer()
                        Button("Next month", systemImage: "chevron.right") { move(by: 1) }
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    LabeledContent("Hours", value: report.totalMinutes.asHours)
                    ForEach(report.totals) { total in
                        LabeledContent("Amount excl. VAT") {
                            AmountText(amount: total.amount, currency: total.currency)
                        }
                    }
                }
                ForEach(report.customers) { customer in
                    Section(customer.name ?? "Unknown customer") {
                        ForEach(customer.projects) { project in
                            LabeledContent(
                                project.name
                                    ?? (project.projectId == nil ? "No project" : "Unknown project"),
                                value: project.minutes.asHours)
                        }
                        LabeledContent("Total") {
                            VStack(alignment: .trailing) {
                                Text(customer.minutes.asHours)
                                if let amount = customer.amount {
                                    AmountText(amount: amount, currency: customer.currency)
                                }
                            }
                        }
                        .bold()
                    }
                }
            }
            .monospacedDigit()
            .navigationTitle("Report")
            .toolbar { AmountLockButton() }
            .onDisappear { amounts.lock() }
        }
    }

    private func move(by months: Int) {
        month = Calendar.current.date(byAdding: .month, value: months, to: month)!
    }
}
