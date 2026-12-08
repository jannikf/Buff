import AppKit
import SwiftUI

/// State for one open panel. Changing scope or tone re-runs the rewrite; results are cached per combination.
@MainActor
final class RewriteSession: ObservableObject {
    enum Phase: Equatable {
        case idle
        case streaming
        case done
        case failed(String)
    }

    let original: String
    let sourceApp: NSRunningApplication?
    let presetName: String?
    private let settings: AppSettings

    @Published var scope: Scope {
        didSet { if scope != oldValue { run(debounce: true) } }
    }
    @Published var tone: Tone {
        didSet { if tone != oldValue && scope.allowsTone { run(debounce: true) } }
    }
    @Published var showDiff: Bool
    @Published private(set) var output = ""
    @Published private(set) var phase: Phase = .idle

    private var task: Task<Void, Never>?
    private var cache: [String: String] = [:]

    init(original: String, sourceApp: NSRunningApplication?, scope: Scope, tone: Tone,
         presetName: String?, showDiff: Bool, settings: AppSettings) {
        self.original = original
        self.sourceApp = sourceApp
        self.scope = scope
        self.tone = tone
        self.presetName = presetName
        self.showDiff = showDiff
        self.settings = settings
    }

    var modelName: String { settings.model(for: settings.provider) }

    /// The text that Enter will paste; nil until a rewrite has finished.
    var finalText: String? { phase == .done && !output.isEmpty ? output : nil }

    var hasSelection: Bool { !original.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    func start() { run(debounce: false) }

    func regenerate() {
        cache[cacheKey] = nil
        run(debounce: false)
    }

    func cancel() {
        task?.cancel()
        task = nil
    }

    private var cacheKey: String { "\(scope.rawValue)-\(scope.allowsTone ? tone.rawValue : -1)" }

    private func run(debounce: Bool) {
        task?.cancel()
        guard hasSelection else {
            phase = .failed("No text selected. Select some text and press the shortcut again.")
            return
        }
        if let problem = settings.configurationProblem {
            phase = .failed(problem)
            return
        }
        if let cached = cache[cacheKey] {
            output = cached
            phase = .done
            return
        }

        output = ""
        phase = .streaming
        let key = cacheKey
        let request = PromptBuilder.request(
            text: original, scope: scope, tone: tone, customInstructions: settings.customInstructions
        )
        let client = settings.makeClient()

        task = Task { [weak self] in
            // Arrow-key spamming shouldn't fire a request per keypress.
            if debounce { try? await Task.sleep(nanoseconds: 250_000_000) }
            guard !Task.isCancelled else { return }
            do {
                var raw = ""
                for try await delta in client.stream(request) {
                    raw += delta
                    self?.output = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                }
                guard let self, !Task.isCancelled else { return }
                let cleaned = OutputCleaner.clean(raw, original: original)
                if cleaned.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { throw LLMError.emptyResponse }
                output = cleaned
                cache[key] = cleaned
                phase = .done
            } catch is CancellationError {
            } catch let error as URLError where error.code == .cancelled {
            } catch {
                guard let self, !Task.isCancelled else { return }
                phase = .failed(error.localizedDescription)
            }
        }
    }
}
