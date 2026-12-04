import SwiftUI

struct ConnectView: View {
    @Bindable var vpn: VPNManager
    @Bindable var session: SessionStore
    @State private var working = false
    @State private var showSettings = false
    @State private var showWireGuardExport = false
    #if os(iOS)
    @State private var showScanner = false
    #endif

    var body: some View {
        ZStack {
            Color(red: 0.06, green: 0.07, blue: 0.09)
                .ignoresSafeArea()

            VStack(spacing: 28) {
                VStack(spacing: 8) {
                    Text("PSVPN")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(vpn.statusMessage)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.65))
                }

                Button {
                    Task { await toggle() }
                } label: {
                    ZStack {
                        Circle()
                            .fill(ringColor.opacity(0.2))
                            .frame(width: 200, height: 200)
                        Circle()
                            .stroke(ringColor, lineWidth: 4)
                            .frame(width: 170, height: 170)
                        if working {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Text(buttonTitle)
                                .font(.headline)
                                .foregroundStyle(.white)
                        }
                    }
                }
                .disabled(working)

                HStack(spacing: 20) {
                    #if os(iOS)
                    Button("Scan setup QR") {
                        showScanner = true
                    }
                    #endif
                    Button("Settings") {
                        showSettings = true
                    }
                }
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.5))
            }
            .padding()
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(session: session)
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $showScanner) {
            SetupQRScannerView(session: session) { wg in
                vpn.pendingExportConfig = wg
                showWireGuardExport = true
            }
        }
        .sheet(isPresented: $showWireGuardExport) {
            let config = vpn.pendingExportConfig
                ?? SharedStorage.defaults.string(forKey: PSVPNConstants.wgConfigKey)
            if let config {
                WireGuardExportSheet(
                    wgConfig: config,
                    apiURL: session.serverURL,
                    enrollToken: session.enrollToken
                )
            }
        }
        #endif
        .onChange(of: vpn.status) { _, new in
            if new == .needsWireGuardImport {
                showWireGuardExport = true
            }
        }
        .task { await vpn.refreshStatus() }
    }

    private var ringColor: Color {
        switch vpn.status {
        case .connected: Color(red: 0.2, green: 0.85, blue: 0.55)
        case .connecting: Color(red: 0.95, green: 0.75, blue: 0.25)
        case .error: Color(red: 0.95, green: 0.35, blue: 0.35)
        case .disconnected: Color(red: 0.35, green: 0.55, blue: 0.95)
        case .needsWireGuardImport: Color(red: 0.55, green: 0.65, blue: 0.95)
        }
    }

    private var buttonTitle: String {
        switch vpn.status {
        case .connected: "Disconnect"
        case .needsWireGuardImport: "Show QR"
        default: "Connect"
        }
    }

    private func toggle() async {
        if vpn.status == .needsWireGuardImport {
            showWireGuardExport = true
            return
        }
        if vpn.status == .connected {
            vpn.disconnect()
            return
        }
        working = true
        defer { working = false }
        do {
            try await session.ensureTunnelConfig()
            await vpn.connect()
        } catch {
            vpn.status = .error
            vpn.statusMessage = error.localizedDescription
        }
    }
}