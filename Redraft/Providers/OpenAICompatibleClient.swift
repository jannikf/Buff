import Foundation

/// OpenRouter, OpenAI, Gemini (OpenAI endpoint), Ollama, LM Studio and custom endpoints.
struct OpenAICompatibleClient: LLMClient {
    let config: ProviderConfig

    func stream(_ request: RewriteRequest) -> AsyncThrowingStream<String, Error> {
        let config = self.config
        return HTTP.streamLines(
            request: { try Self.makeRequest(config: config, request: request) },
            handle: { try StreamParsing.openAIChunk($0) }
        )
    }

    func listModels() async throws -> [String] {
        var req = URLRequest(url: try config.url("/models"))
        applyHeaders(&req, config: config)
        let (data, response) = try await HTTP.session.data(for: req)
        try HTTP.check(response, data: data)
        return StreamParsing.modelIDs(in: data)
    }

    static func makeRequest(config: ProviderConfig, request: RewriteRequest) throws -> URLRequest {
        var req = URLRequest(url: try config.url("/chat/completions"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        applyHeaders(&req, config: config)

        var body: [String: Any] = [
            "model": config.model,
            "stream": true,
            "messages": [
                ["role": "system", "content": request.system],
                ["role": "user", "content": request.user],
            ],
        ]
        if config.kind == .openRouter {
            // Rewriting is a light task: keep reasoning short and out of the stream.
            body["reasoning"] = ["effort": "low", "exclude": true]
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        return req
    }
}

private func applyHeaders(_ req: inout URLRequest, config: ProviderConfig) {
    if !config.apiKey.isEmpty {
        req.setValue("Bearer \(config.apiKey)", forHTTPHeaderField: "Authorization")
    }
    if config.kind == .openRouter {
        req.setValue("Redraft", forHTTPHeaderField: "X-Title")
    }
}
