import Foundation

/// Pure parsing helpers for server-sent-event streams. Kept free of networking so they're testable.
enum StreamParsing {
    enum Event: Equatable {
        case text(String)
        case ignore
        case done
    }

    /// Returns the payload of a `data:` line, or nil for comments, `event:` lines and blanks.
    static func sseData(_ line: String) -> String? {
        guard line.hasPrefix("data:") else { return nil }
        return String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces)
    }

    /// OpenAI-compatible chat-completions chunk.
    static func openAIChunk(_ data: String) throws -> Event {
        if data == "[DONE]" { return .done }
        guard let json = object(data) else { return .ignore }
        if let message = errorMessage(json) { throw LLMError.provider(message) }
        guard let choices = json["choices"] as? [[String: Any]], let first = choices.first else { return .ignore }
        if let delta = first["delta"] as? [String: Any], let content = delta["content"] as? String, !content.isEmpty {
            return .text(content)
        }
        return .ignore
    }

    /// Anthropic Messages API stream event.
    static func anthropicEvent(_ data: String) throws -> Event {
        guard let json = object(data), let type = json["type"] as? String else { return .ignore }
        switch type {
        case "content_block_delta":
            guard let delta = json["delta"] as? [String: Any],
                  delta["type"] as? String == "text_delta",
                  let text = delta["text"] as? String else { return .ignore }
            return .text(text)
        case "message_delta":
            if let delta = json["delta"] as? [String: Any], delta["stop_reason"] as? String == "refusal" {
                throw LLMError.provider("The model declined to rewrite this text.")
            }
            return .ignore
        case "message_stop":
            return .done
        case "error":
            throw LLMError.provider(errorMessage(json) ?? "The provider reported an error.")
        default:
            return .ignore
        }
    }

    /// Extracts a message from the common error shapes:
    /// `{"error":{"message":…}}`, `{"error":"…"}`, `{"message":…}`.
    static func errorMessage(in data: Data) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return text.isEmpty ? nil : String(text.prefix(300))
        }
        return errorMessage(json) ?? (json["message"] as? String)
    }

    static func errorMessage(_ json: [String: Any]) -> String? {
        if let error = json["error"] as? [String: Any] { return error["message"] as? String ?? "Unknown provider error." }
        if let error = json["error"] as? String { return error }
        return nil
    }

    /// Model ids from an OpenAI-style or Anthropic `/models` response.
    static func modelIDs(in data: Data) -> [String] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        let list = (json["data"] as? [[String: Any]]) ?? (json["models"] as? [[String: Any]]) ?? []
        return list.compactMap { ($0["id"] as? String) ?? ($0["name"] as? String) }
            .map { $0.hasPrefix("models/") ? String($0.dropFirst(7)) : $0 }
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    /// OpenRouter `/models`: text-output, streamable models with prices converted to USD per million tokens.
    static func modelInfos(in data: Data) -> [ModelInfo] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = json["data"] as? [[String: Any]] else { return [] }
        return list.compactMap { entry -> ModelInfo? in
            guard let id = entry["id"] as? String, !id.hasSuffix(":batch") else { return nil }
            if let arch = entry["architecture"] as? [String: Any],
               let outputs = arch["output_modalities"] as? [String], outputs != ["text"] { return nil }
            let pricing = entry["pricing"] as? [String: Any]
            func perMillion(_ key: String) -> Double? {
                guard let raw = pricing?[key] else { return nil }
                let value = (raw as? String).flatMap(Double.init) ?? (raw as? Double)
                guard let value, value >= 0 else { return nil } // OpenRouter uses -1 for variable pricing
                return (value * 1_000_000 * 1_000).rounded() / 1_000
            }
            return ModelInfo(
                id: id,
                name: entry["name"] as? String,
                inputPerMillion: perMillion("prompt"),
                outputPerMillion: perMillion("completion"),
                contextLength: entry["context_length"] as? Int,
                created: entry["created"] as? Double
            )
        }
        .sorted { $0.id.localizedCaseInsensitiveCompare($1.id) == .orderedAscending }
    }

    private static func object(_ data: String) -> [String: Any]? {
        try? JSONSerialization.jsonObject(with: Data(data.utf8)) as? [String: Any]
    }
}
