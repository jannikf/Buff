import SwiftUI

struct RewriteView: View {
    @ObservedObject var session: RewriteSession
    @State private var showOriginal = false

    var body: some View {
        VStack(spacing: 0) {
            controls
                .padding(.horizontal, Theme.contentPadding)
                .padding(.top, 14)
                .padding(.bottom, 10)

            Divider()

            ScrollView {
                result
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Theme.contentPadding)
            }
            .frame(maxHeight: .infinity)

            if session.hasSelection {
                Divider()
                DisclosureGroup(isExpanded: $showOriginal) {
                    ScrollView {
                        Text(session.original)
                            .font(Theme.originalFont)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 90)
                } label: {
                    Text("Original").font(Theme.hintFont).foregroundStyle(.secondary)
                }
                .padding(.horizontal, Theme.contentPadding)
                .padding(.vertical, 6)
            }

            Divider()
            footer
                .padding(.horizontal, Theme.contentPadding)
                .padding(.vertical, 8)
        }
        .frame(minWidth: 420, minHeight: 240)
    }

    // MARK: Sections

    private var controls: some View {
        HStack(spacing: 12) {
            Picker("Scope", selection: $session.scope) {
                ForEach(Scope.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .help("Scope: ← / → or 1–4")

            Picker("Tone", selection: $session.tone) {
                ForEach(Tone.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .disabled(!session.scope.allowsTone)
            .opacity(session.scope.allowsTone ? 1 : 0.4)
            .help(session.scope.allowsTone ? "Tone: ↑ / ↓" : "Tone doesn't apply to Fix")
        }
    }

    @ViewBuilder
    private var result: some View {
        switch session.phase {
        case .failed(let message):
            VStack(alignment: .leading, spacing: 10) {
                Label(message, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                if session.hasSelection {
                    HStack {
                        Button("Try Again") { session.regenerate() }
                        Button("Open Settings…") { openSettings(.provider) }
                    }
                } else {
                    Button("Open Settings…") { openSettings(.general) }
                }
            }
        case _ where session.phase == .idle || (session.phase == .streaming && session.output.isEmpty):
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Rewriting…").foregroundStyle(.secondary)
            }
        default:
            resultText
                .font(Theme.resultFont)
                .textSelection(.enabled)
                .lineSpacing(3)
        }
    }

    private func openSettings(_ tab: SettingsTab) {
        RedraftController.shared.dismiss(session, reason: "open settings")
        SettingsWindowController.shared.show(tab: tab)
    }

    private var resultText: Text {
        if session.showDiff, session.phase == .done,
           let segments = WordDiff.diff(session.original, session.output) {
            return Text(Self.attributed(segments))
        }
        return Text(session.output)
    }

    private var footer: some View {
        HStack(spacing: 14) {
            status
            Spacer()
            hint("⌘D", session.showDiff ? "Hide changes" : "Show changes")
            hint("⌘R", "Retry")
            hint("⌘C", "Copy")
            hint("esc", "Cancel")
            hint("↩", "Paste").opacity(session.finalText == nil ? 0.4 : 1)
        }
        .font(Theme.hintFont)
    }

    @ViewBuilder
    private var status: some View {
        HStack(spacing: 6) {
            if session.phase == .streaming {
                ProgressView().controlSize(.mini)
            }
            Text([session.presetName, session.modelName].compactMap { $0 }.joined(separator: " · "))
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(.tertiary)
        }
    }

    private func hint(_ key: String, _ label: String) -> some View {
        HStack(spacing: 4) {
            Text(key)
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(RoundedRectangle(cornerRadius: 3).fill(.quaternary))
            Text(label).foregroundStyle(.secondary)
        }
    }

    static func attributed(_ segments: [DiffSegment]) -> AttributedString {
        var out = AttributedString()
        for segment in segments {
            var piece = AttributedString(segment.text)
            switch segment.kind {
            case .same:
                break
            case .inserted:
                piece.backgroundColor = Theme.insertedBackground
            case .removed:
                if segment.text.allSatisfy(\.isWhitespace) { continue }
                piece.foregroundColor = Theme.removedForeground
                piece.strikethroughStyle = Text.LineStyle(pattern: .solid)
            }
            out += piece
        }
        return out
    }
}
