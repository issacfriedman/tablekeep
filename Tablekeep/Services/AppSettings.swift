import Foundation
import Observation
import Security

@MainActor @Observable
final class AppSettings {
    static let shared = AppSettings()
    private let defaults = UserDefaults.standard

    var measurementSystem: MeasurementSystemPreference {
        didSet { defaults.set(measurementSystem.rawValue, forKey: Keys.measurementSystem) }
    }
    var iCloudSyncEnabled: Bool {
        didSet { defaults.set(iCloudSyncEnabled, forKey: Keys.iCloudSync) }
    }
    var aiModel: String {
        didSet { defaults.set(aiModel, forKey: Keys.aiModel) }
    }
    var realtimeModel: String {
        didSet { defaults.set(realtimeModel, forKey: Keys.realtimeModel) }
    }
    var embeddingModel: String {
        didSet { defaults.set(embeddingModel, forKey: Keys.embeddingModel) }
    }
    var customEndpoint: String {
        didSet { defaults.set(customEndpoint, forKey: Keys.customEndpoint) }
    }
    var householdStaples: [String] {
        didSet { defaults.set(householdStaples, forKey: Keys.staples) }
    }
    private(set) var apiKeyConfigured: Bool

    private init() {
        measurementSystem = MeasurementSystemPreference(rawValue: defaults.string(forKey: Keys.measurementSystem) ?? "") ?? .original
        iCloudSyncEnabled = defaults.bool(forKey: Keys.iCloudSync)
        aiModel = defaults.string(forKey: Keys.aiModel) ?? "gpt-5.6"
        let storedRealtimeModel = defaults.string(forKey: Keys.realtimeModel)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let retiredRealtimeModels = ["gpt-realtime", "gpt-realtime-mini", "gpt-4o-realtime-preview", "gpt-4o-mini-realtime-preview"]
        let resolvedRealtimeModel = storedRealtimeModel.map(retiredRealtimeModels.contains) == true || storedRealtimeModel?.isEmpty != false
            ? "gpt-realtime-2.1"
            : storedRealtimeModel!
        realtimeModel = resolvedRealtimeModel
        embeddingModel = defaults.string(forKey: Keys.embeddingModel) ?? "text-embedding-3-small"
        customEndpoint = defaults.string(forKey: Keys.customEndpoint) ?? "https://api.openai.com/v1/responses"
        householdStaples = defaults.stringArray(forKey: Keys.staples) ?? ["salt", "black pepper", "olive oil", "water"]
        apiKeyConfigured = KeychainStore.read()?.isEmpty == false
        defaults.set(resolvedRealtimeModel, forKey: Keys.realtimeModel)
    }

    private var usesUITestAPIKey: Bool {
        ProcessInfo.processInfo.arguments.contains("-ui-testing-ai-configured")
    }

    var apiKey: String { usesUITestAPIKey ? "ui-test-key-never-sent" : (KeychainStore.read() ?? "") }
    var hasAPIKey: Bool { usesUITestAPIKey || apiKeyConfigured }

    func saveAPIKey(_ value: String) throws {
        let cleaned = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty { KeychainStore.delete() } else { try KeychainStore.save(cleaned) }
        apiKeyConfigured = !cleaned.isEmpty
    }

    private enum Keys {
        static let measurementSystem = "settings.measurementSystem"
        static let iCloudSync = "settings.iCloudSync"
        static let aiModel = "settings.aiModel"
        static let realtimeModel = "settings.realtimeModel"
        static let embeddingModel = "settings.embeddingModel"
        static let customEndpoint = "settings.customEndpoint"
        static let staples = "settings.staples"
    }
}

private enum KeychainStore {
    static let service = "com.issacfriedman.tablekeep"
    static let account = "openai-api-key"

    static func save(_ value: String) throws {
        delete()
        let data = Data(value.utf8)
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                    kSecAttrAccount as String: account, kSecValueData as String: data,
                                    kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else { throw KeychainError(status: status) }
    }

    static func read() -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                    kSecAttrAccount as String: account, kSecReturnData as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitOne]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func delete() {
        SecItemDelete([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                       kSecAttrAccount as String: account] as CFDictionary)
    }
}

struct KeychainError: LocalizedError {
    let status: OSStatus
    var errorDescription: String? { "The API key could not be stored securely (\(status))." }
}
