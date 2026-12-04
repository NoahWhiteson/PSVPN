import Foundation
import Security
#if canImport(UIKit)
import UIKit
#endif

@Observable
final class SessionStore {
    var serverURL: String {
        didSet {
            UserDefaults.standard.set(serverURL, forKey: PSVPNConstants.serverURLKey)
            groupDefaults.set(serverURL, forKey: PSVPNConstants.serverURLKey)
        }
    }

    var enrollToken: String {
        didSet { KeychainHelper.set(enrollToken, for: PSVPNConstants.enrollTokenKey) }
    }

    private(set) var hasTunnelConfig: Bool

    var tunnelStatusLabel: String {
        hasTunnelConfig ? "Enrolled" : "Not enrolled — tap Connect"
    }
    private var groupDefaults: UserDefaults { SharedStorage.defaults }
    private let privateKeyKey = "wgPrivateKey"

    init() {
        let defaults = SharedStorage.defaults
        serverURL = UserDefaults.standard.string(forKey: PSVPNConstants.serverURLKey) ?? ""
        enrollToken = KeychainHelper.get(PSVPNConstants.enrollTokenKey) ?? ""
        hasTunnelConfig = defaults.string(forKey: PSVPNConstants.wgConfigKey) != nil
        defaults.set(serverURL, forKey: PSVPNConstants.serverURLKey)
    }

    func ensureTunnelConfig() async throws {
        if hasTunnelConfig { return }
        guard !serverURL.isEmpty, !enrollToken.isEmpty else {
            throw EnrollmentError.missingCredentials
        }

        let privateKey: String
        if let saved = KeychainHelper.get(privateKeyKey) {
            privateKey = saved
        } else {
            let keys = WireGuardKeygen.generateKeyPair()
            privateKey = keys.privateKey
            KeychainHelper.set(privateKey, for: privateKeyKey)
            let pub = keys.publicKey
            let enrollment = try await EnrollmentService.enroll(
                serverURL: serverURL,
                token: enrollToken,
                publicKey: pub,
                deviceName: deviceName
            )
            try saveConfig(privateKey: privateKey, enrollment: enrollment)
            return
        }

        let pub = WireGuardKeygen.publicKey(fromPrivateKey: privateKey)
        let enrollment = try await EnrollmentService.enroll(
            serverURL: serverURL,
            token: enrollToken,
            publicKey: pub,
            deviceName: deviceName
        )
        try saveConfig(privateKey: privateKey, enrollment: enrollment)
    }

    func applyServerSetup(api: String, token: String) {
        serverURL = api.trimmingCharacters(in: .whitespacesAndNewlines)
        enrollToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func saveWireGuardConfig(_ config: String) {
        groupDefaults.set(config, forKey: PSVPNConstants.wgConfigKey)
        hasTunnelConfig = true
    }

    @discardableResult
    func resetTunnel() -> Bool {
        groupDefaults.removeObject(forKey: PSVPNConstants.wgConfigKey)
        KeychainHelper.delete(privateKeyKey)
        hasTunnelConfig = false
        return true
    }

    func resetAllCredentials() {
        resetTunnel()
        enrollToken = ""
        KeychainHelper.delete(PSVPNConstants.enrollTokenKey)
        serverURL = ""
    }

    private var deviceName: String {
        #if canImport(UIKit)
        UIDevice.current.name
        #else
        Host.current().localizedName ?? "PSVPN Device"
        #endif
    }

    private func saveConfig(privateKey: String, enrollment: EnrollmentResponse) throws {
        let config = EnrollmentService.buildWgQuickConfig(
            privateKey: privateKey,
            enrollment: enrollment
        )
        guard WgQuickConfig.isWireGuardImportable(config) else {
            resetTunnel()
            throw EnrollmentError.server(0, "WireGuard config invalid — check server endpoint (host:51820, no http://).")
        }
        groupDefaults.set(config, forKey: PSVPNConstants.wgConfigKey)
        hasTunnelConfig = true
    }
}

enum KeychainHelper {
    static func set(_ value: String, for key: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        SecItemDelete(query as CFDictionary)
        var add = query
        add[kSecValueData as String] = data
        SecItemAdd(add as CFDictionary, nil)
    }

    static func get(_ key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let str = String(data: data, encoding: .utf8)
        else { return nil }
        return str
    }

    static func delete(_ key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
        ]
        SecItemDelete(query as CFDictionary)
    }
}