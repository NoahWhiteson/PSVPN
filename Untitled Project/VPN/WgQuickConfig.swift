import Foundation

enum WgQuickConfig {
  static func sanitizeEndpoint(_ raw: String) -> String {
    var e = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    for prefix in ["udp://", "tcp://", "https://", "http://"] {
      if e.lowercased().hasPrefix(prefix) {
        e = String(e.dropFirst(prefix.count))
      }
    }
    return e.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
  }

  /// WireGuard app field order (matches WireGuardKit `asWgQuickConfig`).
  static func build(
    privateKey: String,
    clientAddress: String,
    dns: [String],
    serverPublicKey: String,
    endpoint: String,
    allowedIPs: String
  ) -> String? {
    let priv = WireGuardKeygen.normalizeBase64Key(privateKey)
    let pub = WireGuardKeygen.normalizeBase64Key(serverPublicKey)
    guard WireGuardKeygen.decodeWireGuardKey(priv) != nil,
          WireGuardKeygen.decodeWireGuardKey(pub) != nil
    else { return nil }

    let addr = clientAddress.trimmingCharacters(in: .whitespaces)
    guard addr.contains("/") else { return nil }

    let ep = sanitizeEndpoint(endpoint)
    guard ep.contains(":"), !ep.isEmpty else { return nil }

    let allowed = allowedIPs.trimmingCharacters(in: .whitespaces)
    guard !allowed.isEmpty else { return nil }

    var out = "[Interface]\n"
    out += "PrivateKey = \(priv)\n"
    out += "Address = \(addr)\n"
    let dnsClean = dns.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    if !dnsClean.isEmpty {
      out += "DNS = \(dnsClean.joined(separator: ", "))\n"
    }
    out += "\n[Peer]\n"
    out += "PublicKey = \(pub)\n"
    out += "AllowedIPs = \(allowed)\n"
    out += "Endpoint = \(ep)\n"
    out += "PersistentKeepalive = 25\n"
    return out
  }

  static func isWireGuardImportable(_ text: String) -> Bool {
    let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard t.hasPrefix("[Interface]"), !t.hasPrefix("{") else { return false }
    guard let pkLine = t.split(separator: "\n").first(where: { $0.hasPrefix("PrivateKey") }) else {
      return false
    }
    let parts = pkLine.split(separator: "=", maxSplits: 1)
    guard parts.count == 2 else { return false }
    let key = parts[1].trimmingCharacters(in: .whitespaces)
    return WireGuardKeygen.decodeWireGuardKey(String(key)) != nil
  }
}