import Foundation
import SwiftUI

/// All user preferences. Plain values live in UserDefaults, API keys in the Keychain.
@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private let defaults: UserDefaults
    private var keyCache: [ProviderKind: String] = [:]

    private enum Key {
        static let provider = "provider"
        static let defaultScope = "defaultScope"
        static let defaultTone = "defaultTone"
        static let customInstructions = "customInstructions"
        static let presets = "presets"
        static let showDiff = "showDiffByDefault"
        static let restoreClipboard = "restoreClipboard"
        static let models = "modelByProvider"
        static let baseURLs = "baseURLByProvider"
    }

    @Published var provider: ProviderKind {
        didSet { defaults.set(provider.rawValue, forKey: Key.provider) }
    }
    @Published var defaultScope: Scope {
        didSet { defaults.set(defaultScope.rawValue, forKey: Key.defaultScope) }
    }
    @Published var defaultTone: Tone {
        didSet { defaults.set(defaultTone.rawValue, forKey: Key.defaultTone) }
    }
    @Published var customInstructions: String {
        didSet { defaults.set(customInstructions, forKey: Key.customInstructions) }
    }
    @Published var presets: [Preset] {
        didSet {
            if let data = try? JSONEncoder().encode(presets) { defaults.set(data, forKey: Key.presets) }
            onPresetsChanged?()
        }
    }
    @Published var showDiffByDefault: Bool {
        didSet { defaults.set(showDiffByDefault, forKey: Key.showDiff) }
    }
    @Published var restoreClipboard: Bool {
        didSet { defaults.set(restoreClipboard, forKey: Key.restoreClipboard) }
    }
    @Published private var models: [String: String] {
        didSet { defaults.set(models, forKey: Key.models) }
    }
    @Published private var baseURLs: [String: String] {
        didSet { defaults.set(baseURLs, forKey: Key.baseURLs) }
    }

    /// Set by the hotkey layer so preset shortcuts are re-registered on change.
    var onPresetsChanged: (() -> Void)?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        provider = ProviderKind(rawValue: defaults.string(forKey: Key.provider) ?? "") ?? .openRouter
        defaultScope = Scope(rawValue: defaults.object(forKey: Key.defaultScope) as? Int ?? 0) ?? .polish
        defaultTone = Tone(rawValue: defaults.object(forKey: Key.defaultTone) as? Int ?? -1) ?? .natural
        customInstructions = defaults.string(forKey: Key.customInstructions) ?? ""
        if let data = defaults.data(forKey: Key.presets),
           let decoded = try? JSONDecoder().decode([Preset].self, from: data) {
            presets = decoded
        } else {
            presets = Preset.defaults
        }
        showDiffByDefault = defaults.object(forKey: Key.showDiff) as? Bool ?? false
        restoreClipboard = defaults.object(forKey: Key.restoreClipboard) as? Bool ?? true
        models = defaults.dictionary(forKey: Key.models) as? [String: String] ?? [:]
        baseURLs = defaults.dictionary(forKey: Key.baseURLs) as? [String: String] ?? [:]
    }

    // MARK: Per-provider values

    func model(for provider: ProviderKind) -> String {
        let stored = models[provider.rawValue]?.trimmingCharacters(in: .whitespaces) ?? ""
        return stored.isEmpty ? ModelCatalog.shared.defaultModel(for: provider) : stored
    }

    /// No model chosen, so the active provider's first recommendation is used.
    var followsRecommendation: Bool {
        (models[provider.rawValue] ?? "").trimmingCharacters(in: .whitespaces).isEmpty
            && !Recommendations.models(for: provider).isEmpty
    }

    func setModel(_ model: String, for provider: ProviderKind) {
        models[provider.rawValue] = model
    }

    func baseURL(for provider: ProviderKind) -> String {
        let stored = baseURLs[provider.rawValue]?.trimmingCharacters(in: .whitespaces) ?? ""
        return stored.isEmpty ? provider.defaultBaseURL : stored
    }

    /// The raw override (empty when the default is used), for editing in Settings.
    func baseURLOverride(for provider: ProviderKind) -> String {
        baseURLs[provider.rawValue] ?? ""
    }

    func setBaseURL(_ url: String, for provider: ProviderKind) {
        baseURLs[provider.rawValue] = url
    }

    func apiKey(for provider: ProviderKind) -> String {
        if let cached = keyCache[provider] { return cached }
        let value = Keychain.read(provider.rawValue) ?? ""
        keyCache[provider] = value
        return value
    }

    func setAPIKey(_ key: String, for provider: ProviderKind) {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        keyCache[provider] = trimmed
        Keychain.write(trimmed, for: provider.rawValue)
        objectWillChange.send()
    }

    // MARK: Derived

    /// Returns a human-readable problem if the active provider can't be used yet.
    var configurationProblem: String? {
        if provider.requiresKey && apiKey(for: provider).isEmpty {
            return "Add your \(provider.displayName) API key in Settings."
        }
        if baseURL(for: provider).isEmpty {
            return "Set a base URL for \(provider.displayName) in Settings."
        }
        if model(for: provider).isEmpty {
            return "Choose a model for \(provider.displayName) in Settings."
        }
        return nil
    }

    func makeClient(for provider: ProviderKind? = nil) -> LLMClient {
        let p = provider ?? self.provider
        let config = ProviderConfig(
            kind: p,
            baseURL: baseURL(for: p),
            apiKey: apiKey(for: p),
            model: model(for: p)
        )
        switch p.apiStyle {
        case .openAICompatible: return OpenAICompatibleClient(config: config)
        case .anthropic: return AnthropicClient(config: config)
        }
    }
}
