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
            groupDefaults?.set(serverURL, forKey: PSVPNConstants.serverURLKey)
        }
    }

    var enrollToken: String {
        didSet { KeychainHelper.set(enrollToken, for: PSVPNConstants.enrollTokenKey) }
    }

    private(set) var hasTunnelConfig: Bool
    private let groupDefaults = UserDefaults(suiteName: PSVPNConstants.appGroup)
    private let privateKeyKey = "wgPrivateKey"

    init() {
        serverURL = UserDefaults.standard.string(forKey: PSVPNConstants.serverURLKey) ?? ""
        enrollToken = KeychainHelper.get(PSVPNConstants.enrollTokenKey) ?? ""
        hasTunnelConfig = groupDefaults?.string(forKey: PSVPNConstants.wgConfigKey) != nil
        groupDefaults?.set(serverURL, forKey: PSVPNConstants.serverURLKey)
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
            saveConfig(privateKey: privateKey, enrollment: enrollment)
            return
        }

        let pub = WireGuardKeygen.publicKey(fromPrivateKey: privateKey)
        let enrollment = try await EnrollmentService.enroll(
            serverURL: serverURL,
            token: enrollToken,
            publicKey: pub,
            deviceName: deviceName
        )
        saveConfig(privateKey: privateKey, enrollment: enrollment)
    }

    func resetTunnel() {
        groupDefaults?.removeObject(forKey: PSVPNConstants.wgConfigKey)
        KeychainHelper.delete(privateKeyKey)
        hasTunnelConfig = false
    }

    private var deviceName: String {
        #if canImport(UIKit)
        UIDevice.current.name
        #else
        Host.current().localizedName ?? "PSVPN Device"
        #endif
    }

    private func saveConfig(privateKey: String, enrollment: EnrollmentResponse) {
        let config = EnrollmentService.buildWgQuickConfig(
            privateKey: privateKey,
            enrollment: enrollment
        )
        groupDefaults?.set(config, forKey: PSVPNConstants.wgConfigKey)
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