import Foundation
import Security

public enum OpenAIAPIKeySource: Equatable, Sendable {
    case storedKeychain(masked: String)
    case environment(masked: String)
    case missing

    public var title: String {
        switch self {
        case .storedKeychain: "Saved key"
        case .environment: "Environment"
        case .missing: "Not configured"
        }
    }

    public var detail: String {
        switch self {
        case .storedKeychain(let masked):
            if masked == OpenAIAPIKeyValidator.savedKeyIndicator {
                return "A saved macOS Keychain key is available."
            }
            return "Using macOS Keychain key \(masked)."
        case .environment(let masked):
            return "Using OPENAI_API_KEY \(masked)."
        case .missing:
            return "Paste an OpenAI API key or set OPENAI_API_KEY before launch."
        }
    }

    public var hasUsableKey: Bool {
        switch self {
        case .storedKeychain, .environment: true
        case .missing: false
        }
    }
}

public struct OpenAIAPIKeyResolution: Equatable, Sendable {
    public let key: String?
    public let source: OpenAIAPIKeySource

    public init(key: String?, source: OpenAIAPIKeySource) {
        self.key = key
        self.source = source
    }
}

public enum OpenAIAPIKeyValidator {
    public static let savedKeyIndicator = "saved"

    public static func normalized(_ key: String) -> String {
        key.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func isPlausible(_ key: String) -> Bool {
        let normalized = normalized(key)
        return normalized.hasPrefix("sk-") && normalized.count >= 20
    }

    public static func masked(_ key: String) -> String {
        let normalized = normalized(key)
        guard normalized.count > 8 else { return "••••" }
        return "••••" + normalized.suffix(4)
    }

    public static func resolve(stored: String?, environment: String?) -> OpenAIAPIKeyResolution {
        if let stored = stored.map(normalized), !stored.isEmpty {
            return OpenAIAPIKeyResolution(
                key: stored,
                source: .storedKeychain(masked: masked(stored))
            )
        }

        if let environment = environment.map(normalized), !environment.isEmpty {
            return OpenAIAPIKeyResolution(
                key: environment,
                source: .environment(masked: masked(environment))
            )
        }

        return OpenAIAPIKeyResolution(key: nil, source: .missing)
    }

    public static func resolvePresence(hasStoredKey: Bool, environment: String?) -> OpenAIAPIKeySource {
        if hasStoredKey {
            return .storedKeychain(masked: savedKeyIndicator)
        }

        if let environment = environment.map(normalized), !environment.isEmpty {
            return .environment(masked: masked(environment))
        }

        return .missing
    }
}

public enum OpenAIAPIKeyStore {
    private static let service = "com.example.BenefitVoiceNavigator.openai"
    private static let account = "openai-api-key"

    public static func savedKeyExists() throws -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecUseAuthenticationUI as String: kSecUseAuthenticationUISkip
        ]

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        switch status {
        case errSecSuccess:
            return true
        case errSecItemNotFound:
            return false
        case errSecInteractionNotAllowed:
            return true
        default:
            throw OpenAIAPIKeyStoreError.keychainStatus(status)
        }
    }

    public static func load() throws -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecUseAuthenticationUI as String: kSecUseAuthenticationUISkip
        ]

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        if status == errSecItemNotFound {
            return nil
        }

        guard status == errSecSuccess else {
            throw OpenAIAPIKeyStoreError.keychainStatus(status)
        }

        guard let data = result as? Data,
              let value = String(data: data, encoding: .utf8)
        else {
            throw OpenAIAPIKeyStoreError.invalidStoredData
        }

        return OpenAIAPIKeyValidator.normalized(value)
    }

    public static func save(_ key: String) throws {
        let normalized = OpenAIAPIKeyValidator.normalized(key)
        guard OpenAIAPIKeyValidator.isPlausible(normalized) else {
            throw OpenAIAPIKeyStoreError.invalidKeyFormat
        }

        let data = Data(normalized.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        let update: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, update as CFDictionary)
        if updateStatus == errSecSuccess {
            return
        }

        if updateStatus != errSecItemNotFound {
            throw OpenAIAPIKeyStoreError.keychainStatus(updateStatus)
        }

        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let addStatus = SecItemAdd(add as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw OpenAIAPIKeyStoreError.keychainStatus(addStatus)
        }
    }

    public static func delete() throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw OpenAIAPIKeyStoreError.keychainStatus(status)
        }
    }
}

public enum OpenAIAPIKeyStoreError: LocalizedError, Equatable {
    case invalidKeyFormat
    case invalidStoredData
    case keychainStatus(OSStatus)

    public var errorDescription: String? {
        switch self {
        case .invalidKeyFormat:
            "Enter a valid OpenAI API key. It should start with sk-."
        case .invalidStoredData:
            "The saved OpenAI API key could not be read."
        case .keychainStatus(let status):
            "Keychain operation failed with status \(status)."
        }
    }
}
