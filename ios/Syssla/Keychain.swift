import Foundation
import Security

/// Stores the GitHub token. It stays on this device and is not part of backups.
enum Keychain {
    private static var query: [CFString: Any] { [
        kSecClass: kSecClassGenericPassword,
        kSecAttrService: "la.syss.github",
        kSecAttrAccount: "token",
    ] }

    static func token() -> String? {
        var result: CFTypeRef?
        let search = query.merging([kSecReturnData: true]) { $1 }
        guard SecItemCopyMatching(search as CFDictionary, &result) == errSecSuccess,
            let data = result as? Data
        else { return nil }
        return String(decoding: data, as: UTF8.self)
    }

    static func setToken(_ token: String) throws {
        SecItemDelete(query as CFDictionary)
        let item = query.merging([
            kSecValueData: Data(token.utf8),
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]) { $1 }
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
    }
}
