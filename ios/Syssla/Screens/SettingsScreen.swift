import SwiftUI
import SysslaCore

struct SettingsScreen: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Entries", value: model.state.records.entries.count, format: .number)
                } footer: {
                    Text("Your data is stored on this iPhone and is part of its backups.")
                }
            }
            .navigationTitle("Settings")
        }
    }
}
