#if os(iOS)
import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit

enum WireGuardExport {
    /// WireGuard iOS only accepts raw `wg-quick` text (must start with `[Interface]`).
    static func wireGuardQRString(from wgQuick: String) -> String {
        let t = wgQuick.trimmingCharacters(in: .whitespacesAndNewlines)
        guard WgQuickConfig.isWireGuardImportable(t) else { return t }
        return t
    }

    static func qrImage(for text: String, scale: CGFloat = 10) -> UIImage? {
        let payload = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !payload.isEmpty else { return nil }

        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(payload.utf8)
        filter.correctionLevel = "L"
        guard let output = filter.outputImage else { return nil }

        let moduleScale = scale
        let quietModules: CGFloat = 4
        let scaled = output.transformed(by: CGAffineTransform(scaleX: moduleScale, y: moduleScale))
        let pad = quietModules * moduleScale
        let extent = scaled.extent
        let padded = CGRect(
            x: extent.origin.x - pad,
            y: extent.origin.y - pad,
            width: extent.width + pad * 2,
            height: extent.height + pad * 2
        )

        let context = CIContext()
        guard let cg = context.createCGImage(scaled, from: extent) else { return nil }

        let size = CGSize(width: padded.width, height: padded.height)
        UIGraphicsBeginImageContextWithOptions(size, true, 1)
        defer { UIGraphicsEndImageContext() }
        UIColor.white.setFill()
        UIRectFill(CGRect(origin: .zero, size: size))
        UIImage(cgImage: cg).draw(
            in: CGRect(x: pad, y: pad, width: extent.width, height: extent.height)
        )
        return UIGraphicsGetImageFromCurrentImageContext()
    }
}

struct WireGuardExportSheet: View {
    let wgConfig: String
    var apiURL: String = ""
    var enrollToken: String = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if !apiURL.isEmpty, !enrollToken.isEmpty {
                    SetupQRCodesView(apiURL: apiURL, token: enrollToken, wgQuick: wgConfig)
                } else {
                    legacyBody
                }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var legacyBody: some View {
        ScrollView {
            VStack(spacing: 20) {
                Text("Import in the WireGuard app → scan QR.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                if let ui = WireGuardExport.qrImage(for: wgConfig) {
                    Image(uiImage: ui)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 260)
                        .padding()
                        .background(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                ShareLink(item: wgConfig, subject: Text("PSVPN")) {
                    Label("Share config", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
        .navigationTitle("Add to WireGuard")
    }
}
#endif