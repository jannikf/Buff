import Foundation

/// A model as listed by a provider, with list prices when known (USD per million tokens).
struct ModelInfo: Identifiable, Hashable, Sendable {
    let id: String
    var name: String?
    var inputPerMillion: Double?
    var outputPerMillion: Double?
    var contextLength: Int?
    /// When OpenRouter listed it, in seconds since 1970.
    var created: Double?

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
