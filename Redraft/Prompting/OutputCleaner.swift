import Foundation

/// Removes wrapping that models sometimes add, and restores the selection's surrounding whitespace
/// so pasting doesn't eat a trailing newline.
enum OutputCleaner {
    static func clean(_ output: String, original: String) -> String {
        var s = output.trimmingCharacters(in: .whitespacesAndNewlines)

        if s.hasPrefix("<text>") && s.hasSuffix("</text>") {
            s = String(s.dropFirst(6).dropLast(7)).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        if !original.contains("```"), s.hasPrefix("```"), s.hasSuffix("```"), s.count >= 6 {
            var inner = String(s.dropFirst(3).dropLast(3))
            // Drop a language tag on the opening fence line.
            if let newline = inner.firstIndex(of: "\n") {
                let firstLine = inner[..<newline]
                if !firstLine.contains(" ") { inner = String(inner[inner.index(after: newline)...]) }
            }
            s = inner.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let pairs: [(Character, Character)] = [("\"", "\""), ("“", "”"), ("„", "“"), ("«", "»"), ("'", "'")]
        let trimmedOriginal = original.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.count >= 2, let first = s.first, let last = s.last,
           pairs.contains(where: { $0.0 == first && $0.1 == last }),
           trimmedOriginal.first != first {
            s = String(s.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        return leadingWhitespace(of: original) + s + trailingWhitespace(of: original)
    }

    static func leadingWhitespace(of s: String) -> String {
        String(s.prefix { $0.isWhitespace })
    }

    static func trailingWhitespace(of s: String) -> String {
        guard s.contains(where: { !$0.isWhitespace }) else { return "" }
        return String(s.reversed().prefix { $0.isWhitespace }.reversed())
    }
}
