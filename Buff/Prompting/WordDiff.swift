import Foundation

struct DiffSegment: Equatable {
    enum Kind: Equatable { case same, inserted, removed }
    let kind: Kind
    let text: String
}

/// Word-level diff (LCS over word / whitespace / punctuation tokens).
enum WordDiff {
    /// Above this many token pairs the diff is skipped (returns nil) to keep the UI snappy.
    static let maxCells = 4_000_000

    static func diff(_ old: String, _ new: String) -> [DiffSegment]? {
        let a = tokenize(old), b = tokenize(new)
        let n = a.count, m = b.count
        guard n * m <= maxCells else { return nil }

        // lcs[i][j] = LCS length of a[i...] and b[j...], stored flat.
        var lcs = [Int32](repeating: 0, count: (n + 1) * (m + 1))
        let w = m + 1
        if n > 0 && m > 0 {
            for i in stride(from: n - 1, through: 0, by: -1) {
                for j in stride(from: m - 1, through: 0, by: -1) {
                    lcs[i * w + j] = a[i] == b[j]
                        ? lcs[(i + 1) * w + j + 1] + 1
                        : max(lcs[(i + 1) * w + j], lcs[i * w + j + 1])
                }
            }
        }

        var segments: [DiffSegment] = []
        var removed = "", inserted = ""
        func flushChanges() {
            if !removed.isEmpty { append(.removed, removed) }
            if !inserted.isEmpty { append(.inserted, inserted) }
            removed = ""; inserted = ""
        }
        func append(_ kind: DiffSegment.Kind, _ text: String) {
            if let last = segments.last, last.kind == kind {
                segments[segments.count - 1] = DiffSegment(kind: kind, text: last.text + text)
            } else {
                segments.append(DiffSegment(kind: kind, text: text))
            }
        }

        var i = 0, j = 0
        while i < n || j < m {
            if i < n, j < m, a[i] == b[j] {
                flushChanges()
                append(.same, a[i]); i += 1; j += 1
            } else if j >= m || (i < n && lcs[(i + 1) * w + j] >= lcs[i * w + j + 1]) {
                removed += a[i]; i += 1
            } else {
                inserted += b[j]; j += 1
            }
        }
        flushChanges()
        return segments
    }

    /// Splits into runs of word characters, runs of whitespace, and single punctuation characters.
    static func tokenize(_ s: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var currentClass = -1
        for ch in s {
            let cls: Int
            if ch.isWhitespace { cls = 0 }
            else if ch.isLetter || ch.isNumber || ch == "'" || ch == "’" || ch == "_" { cls = 1 }
            else { cls = 2 }

            if cls == 2 {
                if !current.isEmpty { tokens.append(current); current = "" }
                tokens.append(String(ch))
                currentClass = -1
                continue
            }
            if cls != currentClass, !current.isEmpty {
                tokens.append(current); current = ""
            }
            currentClass = cls
            current.append(ch)
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }
}
