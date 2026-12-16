import Foundation
import Security

/// 保存于 iOS 系统 Keychain 的多账号凭证记录（支持多号秒切与断线热重登）
public struct SavedMudAccount: Codable, Identifiable, Equatable, Sendable {
    public var id: String { "\(serverProfileId)|\(username.lowercased())" }
    public var username: String
    public var password: String
    public var serverProfileId: String
    public var sessionU: String?
    public var sessionP: String?
    public var lastRoleId: String?
    public var lastRoleName: String?
    public var updatedAt: Date

    public init(
        username: String,
        password: String,
        serverProfileId: String,
        sessionU: String? = nil,
        sessionP: String? = nil,
        lastRoleId: String? = nil,
        lastRoleName: String? = nil,
        updatedAt: Date = Date()
    ) {
        self.username = username
        self.password = password
        self.serverProfileId = serverProfileId
        self.sessionU = sessionU
        self.sessionP = sessionP
        self.lastRoleId = lastRoleId
        self.lastRoleName = lastRoleName
        self.updatedAt = updatedAt
    }
}

/// 原生 Keychain 安全保险箱（无第三方依赖）
public enum KeychainVault {
    private static let serviceName = "com.wushenmud.client.accounts"
    private static let accountsKey = "saved_accounts_v1"

    public static func loadAccounts() -> [SavedMudAccount] {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: accountsKey,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess,
              let data = result as? Data,
              let list = try? JSONDecoder().decode([SavedMudAccount].self, from: data) else {
            return []
        }
        return list.sorted { $0.updatedAt > $1.updatedAt }
    }

    public static func upsertAccount(_ account: SavedMudAccount) {
        var list = loadAccounts()
        if let idx = list.firstIndex(where: { $0.id == account.id }) {
            list[idx] = account
        } else {
            list.insert(account, at: 0)
        }
        saveAll(list)
    }

    public static func removeAccount(id: String) {
        var list = loadAccounts()
        list.removeAll { $0.id == id }
        saveAll(list)
    }

    private static func saveAll(_ accounts: [SavedMudAccount]) {
        guard let data = try? JSONEncoder().encode(accounts) else { return }
        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: accountsKey
        ]
        let attributesToUpdate: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock
        ]
        let updateStatus = SecItemUpdate(baseQuery as CFDictionary, attributesToUpdate as CFDictionary)
        if updateStatus == errSecItemNotFound {
            var addQuery = baseQuery
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            SecItemAdd(addQuery as CFDictionary, nil)
        }
    }
}
