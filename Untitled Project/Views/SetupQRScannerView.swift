#if os(iOS)
import AVFoundation
import SwiftUI

struct SetupQRScannerView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var session: SessionStore
    var onWireGuardConfig: ((String) -> Void)?

    @State private var error: String?

    var body: some View {
        NavigationStack {
            ZStack {
                QRScannerRepresentable { code in
                    handleScan(code)
                }
                .ignoresSafeArea()

                VStack {
                    Spacer()
                    Text("Scan server setup QR (Coolify logs) or a WireGuard tunnel QR.")
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                        .padding()
                        .background(.ultraThinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .padding()
                }
            }
            .navigationTitle("Scan QR")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .alert("Couldn't read QR", isPresented: Binding(
                get: { error != nil },
                set: { if !$0 { error = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(error ?? "")
            }
        }
    }

    private func handleScan(_ code: String) {
        guard let parsed = SetupPayload.parse(code) else {
            error = "Not a PSVPN or WireGuard QR."
            return
        }
        switch parsed {
        case let .server(s):
            session.applyServerSetup(api: s.api, token: s.token)
            dismiss()
        case let .client(c):
            session.applyServerSetup(api: c.psvpn.api, token: c.psvpn.token)
            session.saveWireGuardConfig(c.wireguard)
            onWireGuardConfig?(c.wireguard)
            dismiss()
        case let .wireGuardOnly(wg):
            session.saveWireGuardConfig(wg)
            onWireGuardConfig?(wg)
            dismiss()
        }
    }
}

private struct QRScannerRepresentable: UIViewControllerRepresentable {
    let onCode: (String) -> Void

    func makeUIViewController(context: Context) -> QRScannerController {
        let c = QRScannerController()
        c.onCode = onCode
        return c
    }

    func updateUIViewController(_ uiViewController: QRScannerController, context: Context) {}
}

private final class QRScannerController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: ((String) -> Void)?
    private let session = AVCaptureSession()
    private var didEmit = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device)
        else { return }

        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        output.metadataObjectTypes = [.qr]

        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        preview.frame = view.layer.bounds
        view.layer.addSublayer(preview)

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.session.startRunning()
        }
    }

    func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        guard !didEmit,
              let obj = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let str = obj.stringValue
        else { return }
        didEmit = true
        session.stopRunning()
        onCode?(str)
    }
}
#endif