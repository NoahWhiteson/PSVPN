import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var session: SessionStore

    var body: some View {
        NavigationStack {
            Form {
                Section("Server") {
                    TextField("http://your-server:8443", text: $session.serverURL)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                    SecureField("Enrollment token", text: $session.enrollToken)
                }
                Section {
                    Button("Reset VPN profile on this device", role: .destructive) {
                        session.resetTunnel()
                    }
                } footer: {
                    Text("Paste the token from /etc/psvpn/env on your Ubuntu box after install.")
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}