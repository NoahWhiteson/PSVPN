#if os(iOS)
import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit

enum WireGuardExport {
    static func qrImage(for text: String, scale: CGFloat = 8) -> UIImage? {
        let context = CIContext()
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let transformed = output.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let cg = context.createCGImage(transformed, from: transformed.extent) else { return nil }
        return UIImage(cgImage: cg)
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