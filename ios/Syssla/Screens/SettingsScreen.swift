import SwiftUI
import SysslaCore

struct SettingsScreen: View {
    @Environment(AppModel.self) private var model
    @AppStorage(AppModel.syncSetting) private var syncs = true

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Entries", value: model.state.records.entries.count, format: .number)
                } footer: {
                    Text("Your data is stored on this iPhone and is part of its backups.")
                }
                Section {
                    Toggle("Sync with iCloud", isOn: $syncs)
                } footer: {
                    Text(
                        """
                        Keeps a copy in your private iCloud, for a new or second iPhone. A change here is \
                        used the next time the app starts.
                        """)
                }
            }
            .navigationTitle("Settings")
        }
    }
}
