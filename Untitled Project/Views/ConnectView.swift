import SwiftUI

struct ConnectView: View {
    @Bindable var vpn: VPNManager
    @Bindable var session: SessionStore
    @State private var working = false
    @State private var showSettings = false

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
                            Text(vpn.status == .connected ? "Disconnect" : "Connect")
                                .font(.headline)
                                .foregroundStyle(.white)
                        }
                    }
                }
                .disabled(working)

                Button("Server settings") {
                    showSettings = true
                }
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.5))
            }
            .padding()
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(session: session)
        }
        .task { await vpn.refreshStatus() }
    }

    private var ringColor: Color {
        switch vpn.status {
        case .connected: Color(red: 0.2, green: 0.85, blue: 0.55)
        case .connecting: Color(red: 0.95, green: 0.75, blue: 0.25)
        case .error: Color(red: 0.95, green: 0.35, blue: 0.35)
        case .disconnected: Color(red: 0.35, green: 0.55, blue: 0.95)
        }
    }

    private func toggle() async {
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