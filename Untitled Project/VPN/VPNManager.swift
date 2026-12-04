import Foundation

@MainActor
@Observable
final class VPNManager {
    enum Status: String {
        case disconnected
        case connecting
        case connected
        case error
        case needsWireGuardImport
    }

    var status: Status = .disconnected
    var statusMessage: String = "Disconnected"
    var pendingExportConfig: String?

    private var tunnel: any VPNTunneling = WireGuardExternalTunnel()

    #if PSVPN_BUILTIN_TUNNEL
    init() {
        tunnel = BuiltinPacketTunnel()
    }
    #endif

    func connect() async {
        status = .connecting
        statusMessage = "Connecting…"

        do {
            let result = try await tunnel.connect()
            switch result {
            case .connected:
                status = .connected
                statusMessage = "Connected"
            case let .importInWireGuard(config):
                pendingExportConfig = config
                status = .needsWireGuardImport
                statusMessage = "Import in WireGuard app"
            }
        } catch {
            status = .error
            statusMessage = error.localizedDescription
        }
    }

    func disconnect() {
        tunnel.disconnect()
        status = .disconnected
        statusMessage = "Disconnected"
    }

    func refreshStatus() async {
        let s = await tunnel.currentStatus()
        switch s {
        case .connected:
            status = .connected
            statusMessage = "Connected"
        case .disconnected:
            if status != .needsWireGuardImport {
                status = .disconnected
                statusMessage = "Disconnected"
            }
        case .connecting:
            status = .connecting
            statusMessage = "Connecting…"
        }
    }
}

enum VPNConnectResult {
    case connected
    case importInWireGuard(String)
}

enum VPNLinkStatus {
    case disconnected
    case connecting
    case connected
}

protocol VPNTunneling {
    func connect() async throws -> VPNConnectResult
    func disconnect()
    func currentStatus() async -> VPNLinkStatus
}

struct WireGuardExternalTunnel: VPNTunneling {
    func connect() async throws -> VPNConnectResult {
        guard let config = SharedStorage.defaults.string(forKey: PSVPNConstants.wgConfigKey) else {
            throw NSError(
                domain: "PSVPN",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "No tunnel config yet."]
            )
        }
        return .importInWireGuard(config)
    }

    func disconnect() {}

    func currentStatus() async -> VPNLinkStatus {
        .disconnected
    }
}

#if PSVPN_BUILTIN_TUNNEL
import NetworkExtension

struct BuiltinPacketTunnel: VPNTunneling {
    func connect() async throws -> VPNConnectResult {
        let defaults = SharedStorage.defaults
        guard defaults.string(forKey: PSVPNConstants.wgConfigKey) != nil else {
            throw NSError(domain: "PSVPN", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "No tunnel config yet.",
            ])
        }

        let manager = try await loadManager()
        let proto = NETunnelProviderProtocol()
        proto.providerBundleIdentifier = PSVPNConstants.tunnelBundleID
        proto.serverAddress = defaults.string(forKey: PSVPNConstants.serverURLKey) ?? "PSVPN"
        manager.localizedDescription = "PSVPN"
        manager.protocolConfiguration = proto
        manager.isEnabled = true
        try await manager.saveToPreferences()
        try await manager.loadFromPreferences()
        try manager.connection.startVPNTunnel()
        return .connected
    }

    func disconnect() {
        Task {
            if let manager = try? await loadManager() {
                manager.connection.stopVPNTunnel()
            }
        }
    }

    func currentStatus() async -> VPNLinkStatus {
        guard let manager = try? await loadManager() else { return .disconnected }
        switch manager.connection.status {
        case .connected: return .connected
        case .connecting, .reasserting: return .connecting
        default: return .disconnected
        }
    }

    private func loadManager() async throws -> NETunnelProviderManager {
        let managers = try await NETunnelProviderManager.loadAllFromPreferences()
        if let existing = managers.first(where: {
            ($0.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier
                == PSVPNConstants.tunnelBundleID
        }) {
            return existing
        }
        return NETunnelProviderManager()
    }
}
#endif