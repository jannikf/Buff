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
        case noSelection
        case notConfigured(String)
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

    /// "anthropic/claude-sonnet-5.5" → "sonnet-5.5".
    var shortModelName: String {
        var name = modelName.split(separator: "/").last.map(String.init) ?? modelName
        if name.hasPrefix("claude-") { name.removeFirst(7) }
        return name
    }

    var isConfigured: Bool { settings.configurationProblem == nil }

    var providerName: String { settings.provider.displayName }

    /// The shortcut that opened the panel, for the "no selection" hint.
    var shortcutKeys: [String] { ["⌃", "⌥", "⇧", "⌘", "A"] }

    var originalWordCount: Int { DiffStats.wordCount(original) }

    /// One-liners get the compact panel.
    var isShortText: Bool { original.count <= 90 && !original.contains("\n") }
    var isLongText: Bool { original.count > 500 || original.filter { $0 == "\n" }.count > 3 }

    /// Diff against the original once a result is in.
    var stats: DiffStats? {
        guard phase == .done, !output.isEmpty else { return nil }
        if let cachedStats, cachedStats.output == output { return cachedStats.stats }
        let segments = WordDiff.diff(original, output)
        let stats = DiffStats(segments: segments, original: original)
        cachedStats = (output, stats)
        return stats
    }
    private var cachedStats: (output: String, stats: DiffStats)?

    /// The text that Enter will paste; nil until a rewrite has finished.
    var finalText: String? { phase == .done && !output.isEmpty ? output : nil }

    var hasSelection: Bool { !original.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    func start() { run(debounce: false) }

    /// Shows the error state without a request, for `--demo-panel error`.
    func showFailureForDemo(_ message: String) { phase = .failed(message) }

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
            phase = .noSelection
            return
        }
        if let problem = settings.configurationProblem {
            phase = .notConfigured(problem)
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
