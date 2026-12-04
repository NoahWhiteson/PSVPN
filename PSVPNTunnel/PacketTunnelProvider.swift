import NetworkExtension
import WireGuardKit

final class PacketTunnelProvider: NEPacketTunnelProvider {
    private lazy var adapter: WireGuardAdapter = {
        WireGuardAdapter(with: self) { _, _ in }
    }()

    override func startTunnel(options: [String: NSObject]?, completionHandler: @escaping (Error?) -> Void) {
        guard
            let text = UserDefaults(suiteName: PSVPNConstants.appGroup)?
                .string(forKey: PSVPNConstants.wgConfigKey),
            let tunnelConfiguration = try? TunnelConfiguration(fromWgQuickConfig: text)
        else {
            completionHandler(NSError(domain: "PSVPN", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Missing WireGuard config in app group",
            ]))
            return
        }

        adapter.start(tunnelConfiguration: tunnelConfiguration) { error in
            completionHandler(error)
        }
    }

    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        adapter.stop { _ in completionHandler() }
    }
}