import Foundation

private struct EnrollRequest: Encodable {
    let publicKey: String
    let deviceName: String

    enum CodingKeys: String, CodingKey {
        case publicKey = "public_key"
        case deviceName = "device_name"
    }
}

struct EnrollmentResponse: Decodable {
    let clientAddress: String
    let serverPublicKey: String
    let endpoint: String
    let dns: [String]
    let allowedIPs: String

    enum CodingKeys: String, CodingKey {
        case clientAddress = "client_address"
        case serverPublicKey = "server_public_key"
        case endpoint
        case dns
        case allowedIPs = "allowed_ips"
    }
}

enum EnrollmentError: LocalizedError {
    case missingCredentials
    case badURL
    case server(Int, String)

    var errorDescription: String? {
        switch self {
        case .missingCredentials:
            "Set server URL and enrollment token in Settings."
        case .badURL:
            "Server URL is invalid."
        case let .server(code, message):
            "Server error (\(code)): \(message)"
        }
    }
}

enum EnrollmentService {
    static func enroll(
        serverURL: String,
        token: String,
        publicKey: String,
        deviceName: String
    ) async throws -> EnrollmentResponse {
        guard var base = URL(string: serverURL.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            throw EnrollmentError.badURL
        }
        if base.scheme == nil {
            base = URL(string: "http://" + serverURL.trimmingCharacters(in: .whitespacesAndNewlines))!
        }
        let url = base.appendingPathComponent("v1/enroll")

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let body = EnrollRequest(publicKey: publicKey, deviceName: deviceName)
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw EnrollmentError.server(0, "No response")
        }
        guard (200 ... 299).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? "unknown"
            throw EnrollmentError.server(http.statusCode, body)
        }
        return try JSONDecoder().decode(EnrollmentResponse.self, from: data)
    }

    static func buildWgQuickConfig(
        privateKey: String,
        enrollment: EnrollmentResponse
    ) -> String {
        let pk = WireGuardKeygen.normalizeBase64Key(privateKey)
        let serverPk = WireGuardKeygen.normalizeBase64Key(enrollment.serverPublicKey)
        var lines = [
            "[Interface]",
            "PrivateKey = \(pk)",
            "Address = \(enrollment.clientAddress.trimmingCharacters(in: .whitespaces))",
        ]
        let dns = enrollment.dns.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        if !dns.isEmpty {
            lines.append("DNS = \(dns.joined(separator: ", "))")
        }
        lines += [
            "",
            "[Peer]",
            "PublicKey = \(serverPk)",
            "Endpoint = \(enrollment.endpoint.trimmingCharacters(in: .whitespaces))",
            "AllowedIPs = \(enrollment.allowedIPs.trimmingCharacters(in: .whitespaces))",
            "PersistentKeepalive = 25",
        ]
        return lines.joined(separator: "\n")
    }
}