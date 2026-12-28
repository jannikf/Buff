import Foundation

/// A curated pick shown above the full model list.
struct RecommendedModel: Identifiable, Hashable, Sendable {
    let id: String
    let label: String
    let note: String
}

/// The picks in `Resources/recommendations.json`. The app ships with a copy and reads the current
/// one from the repository, so editing the file on `main` changes the picks without a release.
struct RecommendationList: Decodable, Sendable {
    struct Pick: Decodable, Sendable {
        let label: String
        let note: String
        /// Regular expression for the whole OpenRouter id, matching every version of one model family.
        let family: String
        /// USD per million output tokens. Newer models above it are passed over.
        let maxOutputPrice: Double
        /// OpenRouter id used while the model list isn't loaded, or has no match.
        let fallback: String
    }

    static let supportedVersion = 1
    static let url = URL(string: "https://raw.githubusercontent.com/jannikf/Buff/main/Buff/Resources/recommendations.json")!

    let version: Int
    let note: String
    /// Keyed by `ProviderKind.rawValue`, so providers this version doesn't know are ignored.
    let providers: [String: [Pick]]

    static let empty = RecommendationList(version: supportedVersion, note: "", providers: [:])

    static let bundled: RecommendationList = {
        guard let url = Bundle.main.url(forResource: "recommendations", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? decode(data) else { return empty }
        return list
    }()

    static func decode(_ data: Data) throws -> RecommendationList {
        let list = try JSONDecoder().decode(RecommendationList.self, from: data)
        guard list.version == supportedVersion else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Unsupported version \(list.version)"))
        }
        return list
    }

    /// Each pick as the newest affordable model of its family, spelled the way the provider does.
    func models(for provider: ProviderKind, in catalog: [ModelInfo]) -> [RecommendedModel] {
        (providers[provider.rawValue] ?? []).map { pick in
            let newest = catalog
                .filter { model in
                    guard let price = model.outputPerMillion, price <= pick.maxOutputPrice else { return false }
                    return model.id.range(of: "^(?:\(pick.family))$", options: .regularExpression) != nil
                }
                .max { ($0.created ?? 0) < ($1.created ?? 0) }
            let id = ModelCatalog.providerID(for: newest?.id ?? pick.fallback, provider: provider)
            return RecommendedModel(id: id, label: pick.label, note: pick.note)
        }
    }

    /// The first pick of each provider: what people who haven't chosen a model get.
    func defaultModels(in catalog: [ModelInfo]) -> [String: String] {
        Dictionary(uniqueKeysWithValues: ProviderKind.allCases.compactMap { provider in
            models(for: provider, in: catalog).first.map { (provider.rawValue, $0.id) }
        })
    }
}

@MainActor
enum Recommendations {
    static func models(for provider: ProviderKind) -> [RecommendedModel] {
        ModelCatalog.shared.recommendations.models(for: provider, in: ModelCatalog.shared.models)
    }

    /// Shown under the recommendations so the trade-off is explicit.
    static var overkillNote: String { ModelCatalog.shared.recommendations.note }
}
