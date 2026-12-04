import CryptoKit
import Foundation
import Security

enum WireGuardKeygen {
  /// Same clamping as `wg genkey` — CryptoKit-only keys sometimes fail WireGuard QR import.
  static func generateKeyPair() -> (privateKey: String, publicKey: String) {
    var bytes = [UInt8](repeating: 0, count: 32)
    _ = SecRandomCopyBytes(kSecRandomDefault, 32, &bytes)
    clampWireGuardPrivateKey(&bytes)
    let raw = Data(bytes)
    guard let key = try? Curve25519.KeyAgreement.PrivateKey(rawRepresentation: raw) else {
      let k = Curve25519.KeyAgreement.PrivateKey()
      clampWireGuardPrivateKey(&bytes)
      return (
        normalizeBase64Key(k.rawRepresentation.base64EncodedString()),
        normalizeBase64Key(k.publicKey.rawRepresentation.base64EncodedString())
      )
    }
    return (
      normalizeBase64Key(raw.base64EncodedString()),
      normalizeBase64Key(key.publicKey.rawRepresentation.base64EncodedString())
    )
  }

  static func publicKey(fromPrivateKey base64: String) -> String {
    guard let raw = Data(base64Encoded: normalizeBase64Key(base64)),
          let key = try? Curve25519.KeyAgreement.PrivateKey(rawRepresentation: raw)
    else { return "" }
    return normalizeBase64Key(key.publicKey.rawRepresentation.base64EncodedString())
  }

  static func normalizeBase64Key(_ s: String) -> String {
    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let data = Data(base64Encoded: t) ?? Data(base64Encoded: t, options: .ignoreUnknownCharacters)
    else { return t }
    return data.base64EncodedString()
  }

  private static func clampWireGuardPrivateKey(_ key: inout [UInt8]) {
    guard key.count == 32 else { return }
    key[0] &= 248
    key[31] &= 127
    key[31] |= 64
  }
}