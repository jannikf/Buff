import Foundation

enum APIStyle: Sendable {
    /// `POST {base}/chat/completions` with SSE `choices[].delta.content`.
    case openAICompatible
    /// Anthropic Messages API: `POST {base}/messages`.
    case anthropic
}

enum ProviderKind: String, CaseIterable, Codable, Identifiable, Sendable {
    case openRouter
    case openAI
    case anthropic
    case gemini
    case ollama
    case lmStudio
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .openRouter: "OpenRouter"
        case .openAI: "OpenAI"
        case .anthropic: "Anthropic"
        case .gemini: "Google Gemini"
        case .ollama: "Ollama (local)"
        case .lmStudio: "LM Studio (local)"
        case .custom: "Custom (OpenAI-compatible)"
        }
    }

    var apiStyle: APIStyle {
        self == .anthropic ? .anthropic : .openAICompatible
    }

    var defaultBaseURL: String {
        switch self {
        case .openRouter: "https://openrouter.ai/api/v1"
        case .openAI: "https://api.openai.com/v1"
        case .anthropic: "https://api.anthropic.com/v1"
        case .gemini: "https://generativelanguage.googleapis.com/v1beta/openai"
        case .ollama: "http://localhost:11434/v1"
        case .lmStudio: "http://localhost:1234/v1"
        case .custom: ""
        }
    }

    var defaultModel: String {
        switch self {
        case .openRouter: "anthropic/claude-sonnet-5.5"
        case .openAI: "gpt-chat-latest"
        case .anthropic: "claude-sonnet-5-5"
        case .gemini: "gemini-3.8-flash"
        case .ollama: "llama3.2"
        case .lmStudio: ""
        case .custom: ""
        }
    }

    /// Local servers don't need a key; custom endpoints may or may not.
    var requiresKey: Bool {
        switch self {
        case .ollama, .lmStudio, .custom: false
        default: true
        }
    }

    var showsKeyField: Bool {
        switch self {
        case .ollama, .lmStudio: false
        default: true
        }
    }

    var keyPageURL: URL? {
        switch self {
        case .openRouter: URL(string: "https://openrouter.ai/keys")
        case .openAI: URL(string: "https://platform.openai.com/api-keys")
        case .anthropic: URL(string: "https://console.anthropic.com/settings/keys")
        case .gemini: URL(string: "https://aistudio.google.com/apikey")
        default: nil
        }
    }
}
