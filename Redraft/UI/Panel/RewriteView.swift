import SwiftUI

struct RewriteView: View {
    @ObservedObject var session: RewriteSession
    @State private var showOriginal = false

    var body: some View {
        GeometryReader { proxy in
            let compact = proxy.size.width < Theme.compactHeaderWidth
            VStack(spacing: 0) {
                switch session.phase {
                case .noSelection:
                    messageState(
                        symbol: "character.cursor.ibeam",
                        title: "No text selected",
                        detail: "Select some text and press the shortcut again.",
                        keys: session.shortcutKeys
                    )
                case .notConfigured(let problem):
                    messageState(
                        symbol: "key",
                        title: "One step left",
                        detail: problem,
                        action: ("Open Settings…", { openSettings(.provider) })
                    )
                default:
                    header(compact: compact)
                    Divider().overlay(Theme.divider)
                    resultArea(compact: compact)
                    // One-liners use the compact layout without the Original row.
                    if !(compact && session.isShortText) {
                        originalRow
                    }
                    Divider().overlay(Theme.divider)
                    footer(compact: compact)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .background(panelBackground)
        .clipShape(RoundedRectangle(cornerRadius: Theme.panelRadius, style: .continuous))
    }

    private var panelBackground: some View {
        RoundedRectangle(cornerRadius: Theme.panelRadius, style: .continuous)
            .fill(Theme.panelBackground)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.panelRadius, style: .continuous)
                    .strokeBorder(Theme.panelBorder, lineWidth: 1)
            )
    }

    // MARK: Header

    private func header(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // Full labels when they fit; otherwise scope icons only and no "Tone" label.
            ViewThatFits(in: .horizontal) {
                controls(compact: compact)
                controls(compact: true)
            }
            if !compact {
                Text(subtitle)
                    .font(Theme.captionFont)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.leading, 4)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, compact ? 10 : 9)
    }

    private func controls(compact: Bool) -> some View {
        HStack(spacing: 10) {
            ScopeControl(scope: $session.scope, compact: compact)
            Spacer(minLength: 0)
            ToneControl(tone: $session.tone, enabled: session.scope.allowsTone, compact: compact)
        }
    }

    private var subtitle: String {
        session.scope.allowsTone
            ? "\(session.scope.summary) · \(session.tone.summary)"
            : session.scope.summary
    }

    // MARK: Result

    private func resultArea(compact: Bool) -> some View {
        ScrollView {
            Group {
                if case .failed(let message) = session.phase {
                    errorCard(message)
                } else {
                    resultText
                        .font(Theme.resultFont)
                        .lineSpacing(Theme.resultLineSpacing)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.contentPadding)
            .padding(.vertical, compact && session.isShortText ? 12 : 16)
        }
        .frame(maxHeight: .infinity)
        .animation(.easeOut(duration: 0.15), value: session.phase)
    }

    @ViewBuilder
    private var resultText: some View {
        switch session.phase {
        case .idle:
            // Starting: show the original, dimmed, until the rewrite arrives.
            Text(session.original).foregroundStyle(.tertiary)
        case .streaming:
            Text(streamingText)
        default:
            if session.showDiff, let stats = session.stats {
                if stats.isMostlyRewritten {
                    beforeAfter
                } else if let segments = stats.segments {
                    Text(Self.inlineDiff(segments))
                } else {
                    Text(session.output)
                }
            } else {
                Text(session.output)
            }
        }
    }

    /// Rewritten words so far, an accent caret, then the rest of the original dimmed.
    private var streamingText: AttributedString {
        var text = AttributedString(session.output.isEmpty ? "" : session.output + " ")
        var caret = AttributedString("▍")
        caret.foregroundColor = Theme.accent
        text += caret
        // Fix and Polish keep the structure, so the rest of the original is a fair preview of what's coming.
        guard session.scope.rawValue <= Scope.polish.rawValue else { return text }
        let written = DiffStats.wordCount(session.output)
        let remaining = session.original.split(separator: " ", omittingEmptySubsequences: true).dropFirst(written)
        if !remaining.isEmpty {
            var rest = AttributedString(" " + remaining.joined(separator: " "))
            rest.foregroundColor = Color.secondary.opacity(0.55)
            text += rest
        }
        return text
    }

    private var beforeAfter: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("BEFORE").font(Theme.sectionLabelFont).foregroundStyle(Theme.removedForeground)
            Text(Self.struck(session.original))
                .foregroundStyle(.secondary)
            Text("AFTER").font(Theme.sectionLabelFont).foregroundStyle(Theme.afterLabel)
                .padding(.top, 8)
            Text(session.output)
        }
    }

    private func errorCard(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label {
                Text("Couldn't rewrite this").font(.system(size: 14, weight: .semibold))
            } icon: {
                Image(systemName: "exclamationmark.triangle").foregroundStyle(Theme.warning)
            }
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            HStack(spacing: 8) {
                Button("Try Again") { session.regenerate() }.buttonStyle(AccentButtonStyle())
                Button("Open Settings…") { openSettings(.provider) }.buttonStyle(SecondaryButtonStyle())
            }
            .padding(.top, 4)
        }
    }

    // MARK: Original

    private var originalRow: some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider().overlay(Theme.divider)
            Button {
                withAnimation(.easeOut(duration: 0.15)) { showOriginal.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .rotationEffect(.degrees(showOriginal ? 90 : 0))
                    Text("Original").foregroundStyle(.primary.opacity(0.75))
                    Text("· " + originalCaption).foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                }
                .font(Theme.footerFont)
                .padding(.horizontal, Theme.contentPadding)
                .padding(.vertical, 9)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showOriginal {
                ScrollView {
                    Text(session.original)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .lineSpacing(3)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, Theme.contentPadding + 12)
                }
                .frame(maxHeight: 96)
                .padding(.bottom, 10)
            }
        }
    }

    private var originalCaption: String {
        let words = "\(session.originalWordCount) words"
        switch session.phase {
        case .idle:
            return "\(words) · shown above until the rewrite arrives"
        case .done:
            guard let stats = session.stats else { return words }
            if stats.isMostlyRewritten {
                return session.showDiff ? "\(words) · mostly rewritten, so shown as before and after" : "\(words) · mostly rewritten"
            }
            switch stats.changeCount {
            case 0: return "\(words) · no changes"
            case 1: return "\(words) · 1 change"
            default: return "\(words) · \(stats.changeCount) changes"
            }
        default:
            return words
        }
    }

    // MARK: Footer

    private func footer(compact: Bool) -> some View {
        let ready = session.finalText != nil
        let failed: Bool = { if case .failed = session.phase { return true }; return false }()
        let working = session.phase == .streaming || session.phase == .idle
        return HStack(spacing: 14) {
            if working {
                HStack(spacing: 8) {
                    PulsingDots()
                    Text("Rewriting…").foregroundStyle(.secondary)
                }
            } else {
                Text([session.presetName, session.shortModelName].compactMap { $0 }.joined(separator: " · "))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 8)
            if failed {
                KeyHint(key: "⌘R", label: compact ? nil : "Retry")
                KeyHint(key: "⌘,", label: compact ? nil : "Settings")
                KeyHint(key: "esc")
            } else {
                KeyHint(key: "⌘D", label: compact ? nil : "Changes", dimmed: !ready, active: session.showDiff && ready)
                KeyHint(key: "⌘R", label: compact ? nil : "Retry")
                KeyHint(key: "⌘C", label: compact ? nil : "Copy", dimmed: !ready)
                KeyHint(key: "esc")
                Button {
                    RedraftController.shared.accept(session)
                } label: {
                    HStack(spacing: 6) {
                        Text("Paste")
                        Image(systemName: "return").font(.system(size: 11, weight: .bold))
                    }
                }
                .buttonStyle(AccentButtonStyle())
                .disabled(!ready)
            }
        }
        .font(Theme.footerFont)
        .padding(.horizontal, Theme.contentPadding)
        .padding(.vertical, 10)
    }

    // MARK: Empty states

    private func messageState(symbol: String, title: String, detail: String,
                              keys: [String]? = nil, action: (String, () -> Void)? = nil) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 12)
            VStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(Theme.accent)
                    .padding(.bottom, 4)
                Text(title).font(.system(size: 15, weight: .semibold))
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                if let keys {
                    HStack(spacing: 4) { ForEach(keys, id: \.self) { Keycap(key: $0) } }
                        .padding(.top, 4)
                }
                if let action {
                    Button(action.0, action: action.1)
                        .buttonStyle(AccentButtonStyle())
                        .padding(.top, 6)
                }
            }
            .padding(.horizontal, 24)
            Spacer(minLength: 12)
            Divider().overlay(Theme.divider)
            HStack(spacing: 14) {
                Spacer()
                KeyHint(key: "⌘,", label: "Open Settings…")
                KeyHint(key: "esc", label: "Close")
            }
            .padding(.horizontal, Theme.contentPadding)
            .padding(.vertical, 10)
        }
    }

    private func openSettings(_ tab: SettingsTab) {
        RedraftController.shared.dismiss(session, reason: "open settings")
        SettingsWindowController.shared.show(tab: tab)
    }

    // MARK: Diff rendering

    static func inlineDiff(_ segments: [DiffSegment]) -> AttributedString {
        var out = AttributedString()
        for segment in segments {
            var piece = AttributedString(segment.text)
            switch segment.kind {
            case .same:
                break
            case .inserted:
                if segment.text.allSatisfy(\.isWhitespace) { break }
                piece.backgroundColor = Theme.insertedBackground
                piece.foregroundColor = Theme.insertedForeground
                piece.underlineStyle = Text.LineStyle(pattern: .solid, color: Theme.insertedForeground)
            case .removed:
                if segment.text.allSatisfy(\.isWhitespace) { continue }
                // Strike only the words; keep (or add) one plain space before what follows.
                let core = segment.text.trimmingCharacters(in: .whitespacesAndNewlines)
                piece = AttributedString(core)
                piece.foregroundColor = Theme.removedForeground
                piece.strikethroughStyle = Text.LineStyle(pattern: .solid, color: Theme.removedForeground)
                let trailing = segment.text.reversed().prefix { $0.isWhitespace }
                piece += AttributedString(trailing.isEmpty ? " " : String(trailing.reversed()))
            }
            out += piece
        }
        return out
    }

    static func struck(_ text: String) -> AttributedString {
        var a = AttributedString(text)
        a.strikethroughStyle = Text.LineStyle(pattern: .solid, color: Theme.removedForeground.opacity(0.8))
        return a
    }
}
