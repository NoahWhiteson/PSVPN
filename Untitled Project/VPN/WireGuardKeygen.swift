import CryptoKit
import Foundation
import Security

enum WireGuardKeygen {
  private static let keyLength = 32
  /// Visible wg key: 43 alphabet chars + one `=` (not Swift `==`).
  private static let base64Length = 44
  private static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/")

  static func generateKeyPair() -> (privateKey: String, publicKey: String) {
    var bytes = [UInt8](repeating: 0, count: keyLength)
    _ = SecRandomCopyBytes(kSecRandomDefault, keyLength, &bytes)
    clampWireGuardPrivateKey(&bytes)
    return keyPair(fromPrivateBytes: bytes)
  }

  static func publicKey(fromPrivateKey base64: String) -> String {
    guard let raw = decodeWireGuardKey(base64) else { return "" }
    return keyPair(fromPrivateBytes: [UInt8](raw)).publicKey
  }

  static func encodeWireGuardKey(_ data: Data) -> String? {
    guard data.count == keyLength else { return nil }
    return keyToBase64([UInt8](data))
  }

  static func decodeWireGuardKey(_ base64: String) -> Data? {
    let t = base64.trimmingCharacters(in: .whitespacesAndNewlines)
    if let d = keyFromWireGuardBase64(t) { return d }
    if let d = Data(base64Encoded: t), d.count == keyLength {
      return d
    }
    return nil
  }

  static func normalizeBase64Key(_ s: String) -> String {
    guard let data = decodeWireGuardKey(s), let encoded = encodeWireGuardKey(data) else {
      return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    return encoded
  }

  private static func keyPair(fromPrivateBytes bytes: [UInt8]) -> (privateKey: String, publicKey: String) {
    let raw = Data(bytes)
    guard let priv = encodeWireGuardKey(raw),
          let key = try? Curve25519.KeyAgreement.PrivateKey(rawRepresentation: raw),
          let pub = encodeWireGuardKey(key.publicKey.rawRepresentation)
    else {
      let k = Curve25519.KeyAgreement.PrivateKey()
      return (
        encodeWireGuardKey(k.rawRepresentation) ?? "",
        encodeWireGuardKey(k.publicKey.rawRepresentation) ?? ""
      )
    }
    return (priv, pub)
  }

  private static func clampWireGuardPrivateKey(_ key: inout [UInt8]) {
    guard key.count == keyLength else { return }
    key[0] &= 248
    key[31] &= 127
    key[31] |= 64
  }

  private static func encodeBase64Block(_ src: [UInt8]) -> [UInt8] {
    precondition(src.count == 3)
    let v0 = src[0]
    let v1 = src[1]
    let v2 = src[2]
    return [
      UInt8(alphabet[Int((v0 >> 2) & 63)].asciiValue!),
      UInt8(alphabet[Int(((v0 << 4) | (v1 >> 4)) & 63)].asciiValue!),
      UInt8(alphabet[Int(((v1 << 2) | (v2 >> 6)) & 63)].asciiValue!),
      UInt8(alphabet[Int(v2 & 63)].asciiValue!),
    ]
  }

  private static func keyToBase64(_ key: [UInt8]) -> String {
    precondition(key.count == keyLength)
    var out = [UInt8]()
    var i = 0
    while i < 10 {
      out.append(contentsOf: encodeBase64Block(Array(key[i * 3 ..< i * 3 + 3])))
      i += 1
    }
    let tail = encodeBase64Block([key[30], key[31], 0])
    out.append(tail[0])
    out.append(tail[1])
    out.append(tail[2])
    out.append(UInt8(Character("=").asciiValue!))
    return String(bytes: out, encoding: .ascii)!
  }

  private static func decodeBase64Char(_ c: UInt8) -> Int? {
    switch c {
    case UInt8(Character("A").asciiValue!) ... UInt8(Character("Z").asciiValue!):
      return Int(c) - 65
    case UInt8(Character("a").asciiValue!) ... UInt8(Character("z").asciiValue!):
      return Int(c) - 71
    case UInt8(Character("0").asciiValue!) ... UInt8(Character("9").asciiValue!):
      return Int(c) + 4
    case UInt8(Character("+").asciiValue!):
      return 62
    case UInt8(Character("/").asciiValue!):
      return 63
    default:
      return nil
    }
  }

  private static func decodeBase64Block(_ src: [UInt8]) -> Int? {
    guard src.count == 4 else { return nil }
    var val = 0
    for i in 0 ..< 4 {
      guard let v = decodeBase64Char(src[i]) else { return nil }
      val |= v << (18 - 6 * i)
    }
    if val < 0 { return nil }
    return val
  }

  private static func keyFromWireGuardBase64(_ base64: String) -> Data? {
    guard base64.count == base64Length,
          base64.last == "="
    else { return nil }
    let bytes = [UInt8](base64.utf8)
    var key = [UInt8](repeating: 0, count: keyLength)
    var i = 0
    while i < 10 {
      guard let val = decodeBase64Block(Array(bytes[i * 4 ..< i * 4 + 4])) else { return nil }
      key[i * 3] = UInt8((val >> 16) & 0xff)
      key[i * 3 + 1] = UInt8((val >> 8) & 0xff)
      key[i * 3 + 2] = UInt8(val & 0xff)
      i += 1
    }
    guard let val = decodeBase64Block([bytes[40], bytes[41], bytes[42], UInt8(Character("A").asciiValue!)])
    else { return nil }
    if (val & 0xff) != 0 { return nil }
    key[30] = UInt8((val >> 16) & 0xff)
    key[31] = UInt8((val >> 8) & 0xff)
    return Data(key)
  }
}