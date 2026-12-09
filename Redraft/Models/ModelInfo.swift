import Foundation

/// A model as listed by a provider, with list prices when known (USD per million tokens).
struct ModelInfo: Identifiable, Hashable, Sendable {
    let id: String
    var name: String?
    var inputPerMillion: Double?
    var outputPerMillion: Double?
    var contextLength: Int?

    /// Rough size of one rewrite: system prompt (~450 tokens) plus a paragraph in, a paragraph out.
    static let typicalInputTokens = 600.0
    static let typicalOutputTokens = 200.0

    /// Estimated USD for 1,000 typical rewrites (excludes reasoning tokens on thinking models).
    var costPer1000Rewrites: Double? {
        guard let input = inputPerMillion, let output = outputPerMillion else { return nil }
        return (Self.typicalInputTokens * input + Self.typicalOutputTokens * output) / 1_000
    }

    var displayName: String { name ?? id }
}

/// A curated pick shown above the full model list.
struct RecommendedModel: Identifiable, Hashable, Sendable {
    let id: String
    let label: String
    let note: String
}

enum Recommendations {
    /// Picks are based on model tier, speed class and price, chosen for short rewrites where
    /// latency matters more than deep reasoning.
    static func models(for provider: ProviderKind) -> [RecommendedModel] {
        switch provider {
        case .openRouter:
            return [
                RecommendedModel(id: "anthropic/claude-sonnet-5.5", label: "Best overall",
                                 note: "High-quality, natural rewrites at a mid-range price. The default."),
                RecommendedModel(id: "anthropic/claude-haiku-5.5", label: "Fastest & cheapest",
                                 note: "Near-instant and very cheap. Ideal for Fix and Polish."),
                RecommendedModel(id: "google/gemini-3.8-flash", label: "Fast alternative",
                                 note: "Quick, low-cost model from Google."),
                RecommendedModel(id: "openai/gpt-6.2-sol", label: "OpenAI alternative",
                                 note: "Same price tier as Sonnet, if you prefer OpenAI's style."),
                RecommendedModel(id: "mistralai/mistral-small-2603", label: "Budget",
                                 note: "Very cheap. Fine for simple corrections."),
            ]
        case .anthropic:
            return [
                RecommendedModel(id: "claude-sonnet-5-5", label: "Best overall",
                                 note: "High-quality, natural rewrites at a mid-range price."),
                RecommendedModel(id: "claude-haiku-5-5", label: "Fastest & cheapest",
                                 note: "Near-instant and very cheap. Ideal for Fix and Polish."),
            ]
        case .gemini:
            return [
                RecommendedModel(id: "gemini-3.8-flash", label: "Best overall", note: "Fast with good quality."),
                RecommendedModel(id: "gemini-3.5-flash-lite", label: "Cheapest", note: "Lowest cost, for simple fixes."),
            ]
        case .openAI:
            return [
                RecommendedModel(id: "gpt-6.2-sol", label: "Best overall", note: "Mid-range price and quality."),
            ]
        case .ollama, .lmStudio, .custom:
            return []
        }
    }

    /// Shown under the recommendations so the trade-off is explicit.
    static let overkillNote = "Top-tier reasoning models (Opus, Fable, GPT-6.2 Astra) cost 2–5× more and are "
        + "noticeably slower. For rewriting a paragraph they rarely do better than the picks above."
}
