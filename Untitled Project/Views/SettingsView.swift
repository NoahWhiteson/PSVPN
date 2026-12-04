import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var session: SessionStore
    #if os(iOS)
    @State private var showScanner = false
    #endif

    var body: some View {
        NavigationStack {
            Form {
                Section("Server") {
                    TextField("http://your-server:8443", text: $session.serverURL)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                        #endif
                    SecureField("Enrollment token", text: $session.enrollToken)
                }
                #if os(iOS)
                Section {
                    Button("Scan setup QR") {
                        showScanner = true
                    }
                } footer: {
                    Text("Scan the QR from server logs after deploy, or a WireGuard tunnel QR.")
                }
                #endif
                Section {
                    Button("Reset VPN profile on this device", role: .destructive) {
                        session.resetTunnel()
                    }
                } footer: {
                    Text("Or paste server URL and token from Coolify runtime logs.")
                }
            }
            .navigationTitle("Settings")
            #if os(iOS)
            .fullScreenCover(isPresented: $showScanner) {
                SetupQRScannerView(session: session)
            }
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}