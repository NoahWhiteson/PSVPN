import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var session: SessionStore
    #if os(iOS)
    @State private var showScanner = false
    @State private var showResetConfirm = false
    @State private var showResetDone = false
    @State private var showResetAllConfirm = false
  #endif

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("http://72.61.3.42:8443", text: $session.serverURL)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        #endif
                    SecureField("Enrollment token", text: $session.enrollToken)
                } header: {
                    Text("Server")
                } footer: {
                    Text("Use http://YOUR_IP:8443 — plain HTTP is allowed for self-hosted PSVPN.")
                }

                Section("This device") {
                    LabeledContent("Tunnel profile") {
                        Text(session.tunnelStatusLabel)
                            .foregroundStyle(.secondary)
                    }
                }

                #if os(iOS)
                Section {
                    Button("Scan setup QR") {
                        showScanner = true
                    }
                } footer: {
                    Text("Server QR from Coolify runtime logs (PSVPN only, not WireGuard).")
                }

                Section {
                    Button("Reset tunnel only…", role: .destructive) {
                        showResetConfirm = true
                    }
                    Button("Reset everything…", role: .destructive) {
                        showResetAllConfirm = true
                    }
                } footer: {
                    Text("Reset tunnel clears keys so Connect enrolls again. Reset everything also clears URL and token.")
                }
                #else
                Section {
                    Button("Reset tunnel only", role: .destructive) {
                        session.resetTunnel()
                    }
                    Button("Reset everything", role: .destructive) {
                        session.resetAllCredentials()
                    }
                }
                #endif
            }
            .navigationTitle("Settings")
            #if os(iOS)
            .fullScreenCover(isPresented: $showScanner) {
                SetupQRScannerView(session: session)
            }
            .confirmationDialog("Reset tunnel?", isPresented: $showResetConfirm, titleVisibility: .visible) {
                Button("Reset tunnel", role: .destructive) {
                    session.resetTunnel()
                    showResetDone = true
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Removes WireGuard keys and config on this iPhone. Your server URL and enrollment token stay saved.")
            }
            .confirmationDialog("Reset all settings?", isPresented: $showResetAllConfirm, titleVisibility: .visible) {
                Button("Reset all", role: .destructive) {
                    session.resetAllCredentials()
                    showResetDone = true
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Clears tunnel, server URL, and enrollment token.")
            }
            .alert("Done", isPresented: $showResetDone) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Tap Connect on the home screen to enroll again.")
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