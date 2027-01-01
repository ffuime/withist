import Foundation
import Security

/// Google のAPIキー。公開リポジトリにもバックアップにも残さず、この端末のキーチェーンだけに置く
enum APIKey {
    private static let query: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword,
        kSecAttrService: "google-places",
        kSecAttrAccount: "api-key",
    ]

    static func load() -> String? {
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query.merging([kSecReturnData: true]) { a, _ in a } as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// 空文字なら消す
    @discardableResult
    static func save(_ key: String) -> Bool {
        SecItemDelete(query as CFDictionary)
        guard !key.isEmpty else { return true }
        let item = query.merging([
            kSecValueData: Data(key.utf8),
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]) { a, _ in a }
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }
}
