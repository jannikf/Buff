import SwiftUI

/// Sends one small rewrite to the active provider, for Settings and the welcome guide.
@MainActor
final class ConnectionTest: ObservableObject {
    enum State: Equatable {
        case idle, running, success(String), failure(String)
    }

    @Published private(set) var state: State = .idle
    private var task: Task<Void, Never>?

    func run(_ settings: AppSettings) {
        reset()
        if let problem = settings.configurationProblem {
            state = .failure(problem)
            return
        }
        state = .running
        let client = settings.makeClient()
        task = Task {
            let sample = "i has went to the store yesterday and buyed three apple"
            let request = PromptBuilder.request(text: sample, scope: .fix, tone: .natural, customInstructions: "")
            let started = Date()
            do {
                var reply = ""
                for try await delta in client.stream(request) { reply += delta }
                guard !Task.isCancelled else { return }
                let cleaned = OutputCleaner.clean(reply, original: sample)
                guard !cleaned.isEmpty else { throw LLMError.emptyResponse }
                let seconds = String(format: "%.1f", Date().timeIntervalSince(started))
                state = .success("“\(cleaned)” (\(seconds)s)")
            } catch {
                guard !Task.isCancelled else { return }
                state = .failure(error.localizedDescription)
            }
        }
    }

    /// Forgets the result, and stops a running test, when the key or provider changes.
    func reset() {
        task?.cancel()
        task = nil
        state = .idle
    }
}
