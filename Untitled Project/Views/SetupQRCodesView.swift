#if os(iOS)
import SwiftUI

/// After enroll: WireGuard scans the tunnel QR; PSVPN scans the combined JSON QR on a new device.
struct SetupQRCodesView: View {
    let apiURL: String
    let token: String
    let wgQuick: String

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 12) {
                    Text("WireGuard app — use this QR")
                        .font(.headline)
                    Text("WireGuard → + → Create from QR code. Not the server/Coolify QR (that is PSVPN-only JSON).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    if WgQuickConfig.isWireGuardImportable(wgQuick) {
                        if let ui = WireGuardExport.qrImage(for: WireGuardExport.wireGuardQRString(from: wgQuick)) {
                            qrImage(ui)
                        }
                    } else {
                        Text("Tunnel config invalid for WireGuard — tap Connect again or reset tunnel in Settings.")
                            .font(.caption)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                    }
                    VStack(spacing: 10) {
                        WireGuardFileExport.exportButtons(for: wgQuick)
                    }
                    .buttonStyle(.bordered)
                    Text("WireGuard → + → Create from file or archive → pick PSVPN.conf or the .zip.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                Divider()

                VStack(spacing: 12) {
                    Text("PSVPN on another iPhone — not WireGuard")
                        .font(.headline)
                    Text("Settings → Scan setup QR")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let combined = combinedQR {
                        qrImage(combined)
                    }
                }
            }
            .padding()
        }
        .navigationTitle("Scan to import")
    }

    private var combinedQR: UIImage? {
        let text = SetupPayload.encodeClient(api: apiURL, token: token, wgQuick: wgQuick)
        return WireGuardExport.qrImage(for: text, scale: 6)
    }

    private func qrImage(_ ui: UIImage) -> some View {
        Image(uiImage: ui)
            .interpolation(.none)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: 280)
            .padding()
            .background(.white)
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
#endif