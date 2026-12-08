import Foundation

/// Anthropic Messages API over raw HTTP (there is no official Swift SDK).
struct AnthropicClient: LLMClient {
    let config: ProviderConfig
    static let apiVersion = "2026-10-21"

    func stream(_ request: RewriteRequest) -> AsyncThrowingStream<String, Error> {
        let config = self.config
        return HTTP.streamLines(
            request: { try Self.makeRequest(config: config, request: request) },
            handle: { try StreamParsing.anthropicEvent($0) }
        )
    }

    func listModels() async throws -> [String] {
        var components = URLComponents(url: try config.url("/models"), resolvingAgainstBaseURL: false)
        components?.queryItems = [URLQueryItem(name: "limit", value: "100")]
        guard let url = components?.url else { throw LLMError.badURL(config.baseURL) }
        var req = URLRequest(url: url)
        Self.applyHeaders(&req, config: config)
        let (data, response) = try await HTTP.session.data(for: req)
        try HTTP.check(response, data: data)
        return StreamParsing.modelIDs(in: data)
    }

    static func makeRequest(config: ProviderConfig, request: RewriteRequest) throws -> URLRequest {
        var req = URLRequest(url: try config.url("/messages"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        applyHeaders(&req, config: config)

        var body: [String: Any] = [
            "model": config.model,
            "max_tokens": 16_000,
            "stream": true,
            "system": request.system,
            "messages": [["role": "user", "content": request.user]],
        ]
        if supportsEffort(config.model) {
            // Rewriting needs little deliberation; low effort keeps latency down.
            body["output_config"] = ["effort": "low"]
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        return req
    }

    /// `output_config.effort` is accepted by Claude 4.6 and later; older models reject it.
    static func supportsEffort(_ model: String) -> Bool {
        let prefixes = [
            "claude-opus-5", "claude-sonnet-5", "claude-haiku-5", "claude-fable-5", "claude-mythos-5",
            "claude-opus-4-6", "claude-opus-4-7", "claude-opus-4-8", "claude-sonnet-4-6",
        ]
        return prefixes.contains { model.hasPrefix($0) }
    }

    private static func applyHeaders(_ req: inout URLRequest, config: ProviderConfig) {
        req.setValue(config.apiKey, forHTTPHeaderField: "x-api-key")
        req.setValue(apiVersion, forHTTPHeaderField: "anthropic-version")
    }
}
