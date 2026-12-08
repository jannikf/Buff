import Foundation

struct ProviderConfig: Sendable {
    let kind: ProviderKind
    let baseURL: String
    let apiKey: String
    let model: String

    func url(_ path: String) throws -> URL {
        var base = baseURL.trimmingCharacters(in: .whitespaces)
        while base.hasSuffix("/") { base.removeLast() }
        guard let url = URL(string: base + path), url.scheme != nil else { throw LLMError.badURL(baseURL) }
        return url
    }
}

struct RewriteRequest: Sendable {
    var system: String
    var user: String
}

protocol LLMClient: Sendable {
    /// Streams text deltas of the model's reply.
    func stream(_ request: RewriteRequest) -> AsyncThrowingStream<String, Error>
    /// Lists model ids the endpoint offers.
    func listModels() async throws -> [String]
}

enum LLMError: LocalizedError, Equatable {
    case badURL(String)
    case http(status: Int, message: String)
    case provider(String)
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .badURL(let url):
            return "Invalid base URL: \(url.isEmpty ? "(empty)" : url)"
        case .http(let status, let message):
            let hint: String
            switch status {
            case 401, 403: hint = " Check your API key."
            case 404: hint = " Check the model name and base URL."
            case 429: hint = " Rate limited, try again shortly."
            case 402: hint = " Your account may be out of credits."
            default: hint = ""
            }
            return message.isEmpty ? "HTTP \(status).\(hint)" : "\(message) (HTTP \(status)).\(hint)"
        case .provider(let message):
            return message
        case .emptyResponse:
            return "The model returned an empty response."
        }
    }
}

enum HTTP {
    static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 90
        config.timeoutIntervalForResource = 300
        return URLSession(configuration: config)
    }()

    /// Throws `LLMError.http` with the provider's error message for non-2xx responses.
    static func check(_ response: URLResponse, bytes: URLSession.AsyncBytes) async throws {
        guard let http = response as? HTTPURLResponse else { return }
        guard !(200..<300).contains(http.statusCode) else { return }
        var body = Data()
        for try await byte in bytes {
            body.append(byte)
            if body.count > 16_384 { break }
        }
        throw LLMError.http(status: http.statusCode, message: StreamParsing.errorMessage(in: body) ?? "")
    }

    static func check(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) else { return }
        throw LLMError.http(status: http.statusCode, message: StreamParsing.errorMessage(in: data) ?? "")
    }

    /// Wraps a line-oriented SSE response into a stream of text deltas.
    static func streamLines(
        request: @escaping @Sendable () throws -> URLRequest,
        handle: @escaping @Sendable (_ data: String) throws -> StreamParsing.Event
    ) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let (bytes, response) = try await session.bytes(for: try request())
                    try await check(response, bytes: bytes)
                    lines: for try await line in bytes.lines {
                        try Task.checkCancellation()
                        guard let data = StreamParsing.sseData(line) else { continue }
                        switch try handle(data) {
                        case .text(let t): continuation.yield(t)
                        case .ignore: continue
                        case .done: break lines
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
