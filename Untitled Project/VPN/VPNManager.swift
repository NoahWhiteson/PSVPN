import Foundation
import NetworkExtension

@MainActor
@Observable
final class VPNManager {
    enum Status: String {
        case disconnected
        case connecting
        case connected
        case error
    }

    var status: Status = .disconnected
    var statusMessage: String = "Disconnected"

    private let defaults = UserDefaults(suiteName: PSVPNConstants.appGroup)

    func connect() async {
        status = .connecting
        statusMessage = "Connecting…"

        do {
            try await ensureTunnelProfile()
            let manager = try await loadManager()
            try manager.connection.startVPNTunnel()
            status = .connected
            statusMessage = "Connected"
        } catch {
            status = .error
            statusMessage = error.localizedDescription
        }
    }

    func disconnect() {
        Task {
            if let manager = try? await loadManager() {
                manager.connection.stopVPNTunnel()
            }
            status = .disconnected
            statusMessage = "Disconnected"
        }
    }

    func refreshStatus() async {
        guard let manager = try? await loadManager() else { return }
        switch manager.connection.status {
        case .connected, .connecting, .reasserting:
            status = manager.connection.status == .connected ? .connected : .connecting
            statusMessage = status == .connected ? "Connected" : "Connecting…"
        default:
            status = .disconnected
            statusMessage = "Disconnected"
        }
    }

    private func ensureTunnelProfile() async throws {
        guard defaults?.string(forKey: PSVPNConstants.wgConfigKey) != nil else {
            throw NSError(
                domain: "PSVPN",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "No tunnel config. Connect once after enrolling."]
            )
        }

        let manager = try await loadManager()
        let proto = NETunnelProviderProtocol()
        proto.providerBundleIdentifier = PSVPNConstants.tunnelBundleID
        proto.serverAddress = "PSVPN"

        if let host = defaults?.string(forKey: PSVPNConstants.serverURLKey) {
            proto.serverAddress = host
        }

        manager.localizedDescription = "PSVPN"
        manager.protocolConfiguration = proto
        manager.isEnabled = true
        try await manager.saveToPreferences()
        try await manager.loadFromPreferences()
    }

    private func loadManager() async throws -> NETunnelProviderManager {
        let managers = try await NETunnelProviderManager.loadAllFromPreferences()
        if let existing = managers.first(where: {
            ($0.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier == PSVPNConstants.tunnelBundleID
        }) {
            return existing
        }
        return NETunnelProviderManager()
    }
}