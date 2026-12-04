import Foundation

/// QR payload: PSVPN app reads JSON; WireGuard app reads raw `[Interface]…` text.
enum SetupPayload {
    static let wireGuardMagic = "[Interface]"

    struct Server: Codable {
        var v = 1
        var api: String
        var token: String
    }

    struct Client: Codable {
        var v = 2
        var psvpn: Server
        var wireguard: String
    }

    static func encodeServer(api: String, token: String) -> String {
        let payload = Server(api: api, token: token)
        guard let data = try? JSONEncoder().encode(payload) else { return "" }
        return "psvpn://setup/\(data.base64EncodedString())"
    }

    static func encodeClient(api: String, token: String, wgQuick: String) -> String {
        let payload = Client(
            psvpn: Server(api: api, token: token),
            wireguard: wgQuick
        )
        guard let data = try? JSONEncoder().encode(payload),
              let json = String(data: data, encoding: .utf8)
        else { return wgQuick }
        return json
    }

    static func parse(_ raw: String) -> Parsed? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.contains(wireGuardMagic), !trimmed.hasPrefix("{") {
            return .wireGuardOnly(trimmed)
        }
        if trimmed.hasPrefix("psvpn://setup/") {
            let b64 = String(trimmed.dropFirst("psvpn://setup/".count))
            if let data = Data(base64Encoded: b64),
               let server = try? JSONDecoder().decode(Server.self, from: data)
            {
                return .server(server)
            }
        }
        if let data = trimmed.data(using: .utf8) {
            if let client = try? JSONDecoder().decode(Client.self, from: data) {
                return .client(client)
            }
            if let server = try? JSONDecoder().decode(Server.self, from: data) {
                return .server(server)
            }
        }
        return nil
    }

    enum Parsed {
        case server(Server)
        case client(Client)
        case wireGuardOnly(String)
    }
}