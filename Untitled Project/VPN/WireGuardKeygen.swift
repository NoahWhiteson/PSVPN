import CryptoKit
import Foundation

enum WireGuardKeygen {
    static func generateKeyPair() -> (privateKey: String, publicKey: String) {
        let key = Curve25519.KeyAgreement.PrivateKey()
        let privateKey = key.rawRepresentation.base64EncodedString()
        let publicKey = key.publicKey.rawRepresentation.base64EncodedString()
        return (privateKey, publicKey)
    }

    static func publicKey(fromPrivateKey base64: String) -> String {
        guard let raw = Data(base64Encoded: base64),
              let key = try? Curve25519.KeyAgreement.PrivateKey(rawRepresentation: raw)
        else { return "" }
        return key.publicKey.rawRepresentation.base64EncodedString()
    }
}