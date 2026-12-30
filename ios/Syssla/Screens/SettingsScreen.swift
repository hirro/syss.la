import SwiftUI
import SysslaCore

struct SettingsScreen: View {
    @Environment(AppModel.self) private var model
    @State private var repository = ""
    @State private var token = ""
    @State private var isImporting = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Entries", value: model.state.records.entries.count, format: .number)
                } footer: {
                    Text("Your data is stored on this iPhone and is part of its backups.")
                }
                Section {
                    TextField("owner/name", text: $repository)
                    SecureField("Access token", text: $token)
                    Button("Import", action: importHours)
                        .disabled(isImporting || repository.isEmpty || token.isEmpty)
                } header: {
                    Text("Import from the old app")
                } footer: {
                    Text(
                        """
                        Copies your hours from the GitHub repository of the old app. Nothing changes there. \
                        Create a [fine-grained token](https://github.com/settings/personal-access-tokens/new) \
                        for only that repository, with read access to Contents. The app doesn't keep it.
                        """)
                }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            }
            .navigationTitle("Settings")
        }
    }

    private func importHours() {
        isImporting = true
        Task {
            defer { isImporting = false }
            do {
                try await model.importHours(
                    from: repository.trimmingCharacters(in: .whitespacesAndNewlines),
                    token: token.trimmingCharacters(in: .whitespacesAndNewlines))
                token = ""
            } catch {
                model.notice = error.localizedDescription
            }
        }
    }
}
