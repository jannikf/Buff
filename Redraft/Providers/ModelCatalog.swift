import Foundation

/// Model list and prices from OpenRouter's public catalog (no key needed). Also used to price models
/// of other providers by matching their ids to OpenRouter's, since list prices are the same.
@MainActor
final class ModelCatalog: ObservableObject {
    static let shared = ModelCatalog()

    @Published private(set) var models: [ModelInfo] = []
    @Published private(set) var isLoading = false
    @Published private(set) var error: String?

    private var byID: [String: ModelInfo] = [:]
    private var loadedAt: Date?

    private static let url = URL(string: "https://openrouter.ai/api/v1/models")!

    func refreshIfNeeded() async {
        if let loadedAt, Date().timeIntervalSince(loadedAt) < 3600, !models.isEmpty { return }
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let (data, response) = try await HTTP.session.data(from: Self.url)
            try HTTP.check(response, data: data)
            let parsed = StreamParsing.modelInfos(in: data)
            models = parsed
            byID = Dictionary(parsed.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            loadedAt = Date()
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Price info for a model id as the given provider spells it.
    func info(for id: String, provider: ProviderKind) -> ModelInfo? {
        guard let key = Self.openRouterID(for: id, provider: provider) else { return nil }
        guard var info = byID[key] else { return nil }
        if provider != .openRouter { info = ModelInfo(id: id, name: info.name, inputPerMillion: info.inputPerMillion,
                                                      outputPerMillion: info.outputPerMillion,
                                                      contextLength: info.contextLength) }
        return info
    }

    /// `claude-sonnet-5-5` (Anthropic) → `anthropic/claude-sonnet-5.5`, `gemini-3.8-flash` → `google/gemini-3.8-flash`.
    nonisolated static func openRouterID(for id: String, provider: ProviderKind) -> String? {
        switch provider {
        case .openRouter:
            return id
        case .anthropic:
            // Anthropic writes versions with a dash (`-5-5`); OpenRouter with a dot (`-5.5`).
            let dotted = id.replacingOccurrences(of: #"-(\d+)-(\d+)$"#, with: "-$1.$2", options: .regularExpression)
            return "anthropic/" + dotted
        case .openAI:
            return "openai/" + id
        case .gemini:
            return "google/" + id
        case .ollama, .lmStudio, .custom:
            return nil
        }
    }
}

enum PriceFormat {
    static func perMillion(_ value: Double?) -> String {
        guard let value else { return "–" }
        if value == 0 { return "Free" }
        return String(format: "$%.2f", value)
    }

    static func per1000(_ value: Double?) -> String {
        guard let value else { return "–" }
        if value == 0 { return "Free" }
        if value < 0.01 { return "<$0.01" }
        return String(format: "$%.2f", value)
    }

    /// "$2.00 in · $10.00 out per M tokens · ≈ $3.20 per 1,000 rewrites"
    static func summary(_ info: ModelInfo) -> String {
        guard info.inputPerMillion != nil else { return "Price unknown" }
        return "\(perMillion(info.inputPerMillion)) in · \(perMillion(info.outputPerMillion)) out per M tokens"
            + " · ≈ \(per1000(info.costPer1000Rewrites)) per 1,000 rewrites"
    }
}
