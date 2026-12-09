import Foundation

/// Summary of a word diff: how many separate edits, and whether the text was mostly rewritten.
struct DiffStats: Equatable {
    let segments: [DiffSegment]?
    /// Number of edit locations (a removal followed by an insertion counts once).
    let changeCount: Int
    /// Share of the original's words that survive unchanged (0...1).
    let keptRatio: Double

    /// Below this, an inline diff is unreadable and before/after is shown instead.
    static let mostlyRewrittenThreshold = 0.45

    var isMostlyRewritten: Bool { segments == nil || keptRatio < Self.mostlyRewrittenThreshold }

    init(segments: [DiffSegment]?, original: String) {
        self.segments = segments
        guard let segments else {
            changeCount = 0
            keptRatio = 0
            return
        }
        var count = 0
        var previous: DiffSegment.Kind = .same
        for segment in segments where !segment.text.allSatisfy(\.isWhitespace) {
            switch segment.kind {
            case .same: break
            case .removed: count += 1
            case .inserted: if previous != .removed { count += 1 }
            }
            previous = segment.kind
        }
        changeCount = count
        let kept = segments.filter { $0.kind == .same }.map { Self.wordCount($0.text) }.reduce(0, +)
        let total = Self.wordCount(original)
        keptRatio = total == 0 ? 1 : Double(kept) / Double(total)
    }

    static func wordCount(_ text: String) -> Int {
        text.split { $0.isWhitespace || $0.isNewline }.count
    }
}
