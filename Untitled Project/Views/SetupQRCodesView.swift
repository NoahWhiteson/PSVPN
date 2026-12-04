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
                    Text("WireGuard app")
                        .font(.headline)
                    Text("Create tunnel → Scan from QR code")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let ui = WireGuardExport.qrImage(for: wgQuick) {
                        qrImage(ui)
                    }
                }

                Divider()

                VStack(spacing: 12) {
                    Text("PSVPN on another iPhone")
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