import Foundation

enum SharedStorage {
    static var defaults: UserDefaults {
        UserDefaults(suiteName: PSVPNConstants.appGroup) ?? .standard
    }
}