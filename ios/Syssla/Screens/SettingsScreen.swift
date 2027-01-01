import SwiftUI
import SysslaCore
import UIKit

struct SettingsScreen: View {
    private static let privacyPolicy = URL(
        string: "https://github.com/hirro/syss.la/blob/main/ios/PRIVACY.md")!

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage(HoursText.setting) private var hoursAsTime = false
    @AppStorage(AppModel.syncSetting) private var syncs = true
    @AppStorage(AppModel.lastBackupSetting) private var lastBackup = 0.0
    @State private var exported: HoursFile?
    @State private var exportProblem: String?

    var body: some View {
        let customers = model.state.records.customers
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        NavigationStack {
            List {
                Section {
                    ForEach(customers.filter { !$0.isArchived }, content: row)
                    NavigationLink {
                        CustomerScreen(customer: Customer(name: ""))
                    } label: {
                        Text("Add customer").fontWeight(.semibold).foregroundStyle(Theme.accent)
                            .frame(minHeight: 44)
                    }
                } header: {
                    header("Customers")
                }
                .listRowBackground(Theme.card)

                Section {
                    Picker("Show hours as", selection: $hoursAsTime) {
                        Text(450.hours(asTime: false)).tag(false)
                        Text(450.hours(asTime: true)).tag(true)
                    }
                    .pickerStyle(.segmented)
                    .controlSize(.large)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                } header: {
                    header("Show hours as")
                }

                Section {
                    Toggle("Back up with iCloud", isOn: $syncs).tint(Theme.orange).frame(minHeight: 44)
                    if syncs {
                        LabeledContent("Last backup") {
                            if lastBackup > 0 {
                                Text(
                                    Date(timeIntervalSince1970: lastBackup),
                                    format: .dateTime.day().month().hour().minute())
                            } else {
                                Text("Not yet")
                            }
                        }
                        .frame(minHeight: 44)
                    }
                    Button(action: export) {
                        Text("Export all hours").fontWeight(.semibold).foregroundStyle(Theme.accent)
                            .frame(minHeight: 44)
                    }
                    .disabled(model.state.records.entries.isEmpty)
                    .sheet(item: $exported) { file in
                        ShareSheet(file: file.url)
                            .presentationDetents([.medium, .large])
                            .ignoresSafeArea()
                    }
                    Link(destination: Self.privacyPolicy) {
                        Text("Privacy policy").fontWeight(.semibold).foregroundStyle(Theme.accent)
                            .frame(minHeight: 44)
                    }
                } header: {
                    header("Your data")
                } footer: {
                    Text(storage).font(.subheadline).foregroundStyle(Theme.secondary)
                }
                .listRowBackground(Theme.card)

                let archived = customers.filter(\.isArchived)
                if !archived.isEmpty {
                    Section {
                        ForEach(archived, content: row)
                    } header: {
                        header("Archived customers")
                    }
                    .listRowBackground(Theme.card)
                }
            }
            .cards()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
            .alert(
                "Your hours could not be exported",
                isPresented: Binding { exportProblem != nil } set: { if !$0 { exportProblem = nil } }
            ) {
            } message: {
                Text(exportProblem ?? "")
            }
        }
    }

    private func export() {
        do {
            exported = try HoursFile(state: model.state)
        } catch {
            exportProblem = error.localizedDescription
        }
    }

    private var storage: String {
        let place =
            if !syncs {
                "Your hours are stored only on this iPhone. If you lose it, they are gone."
            } else if lastBackup == 0 {
                "Your hours are stored on this iPhone. Nothing is in your iCloud yet."
            } else {
                "Your hours are stored on this iPhone and backed up to your own iCloud."
            }
        return syncs == model.syncs
            ? place : place + " The change takes effect the next time the app starts."
    }

    private func header(_ title: String) -> some View {
        Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.secondary).textCase(nil)
    }

    private func row(_ customer: Customer) -> some View {
        NavigationLink {
            CustomerScreen(customer: customer)
        } label: {
            HStack(spacing: 12) {
                Dot(color: model.state.color(of: customer.id))
                Text(customer.name).fontWeight(.semibold)
                Spacer()
                if customer.billableRate == nil {
                    Text("Not billable").foregroundStyle(Theme.secondary)
                }
            }
            .frame(minHeight: 44)
        }
    }
}

/// All entries as a file for a spreadsheet, without rates or amounts.
private struct HoursFile: Identifiable {
    let url = URL.temporaryDirectory.appending(path: "syss.la hours.csv")
    var id: URL { url }

    init(state: AppState) throws {
        try state.csv(calendar: .app, locale: .current).write(to: url, options: .atomic)
    }
}

/// Shares a file on disk. Mail attaches that, but puts CSV that ShareLink hands over as data in the
/// text of the message.
private struct ShareSheet: UIViewControllerRepresentable {
    let file: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [file], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
