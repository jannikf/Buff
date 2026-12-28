import SwiftUI

extension Scope {
    var symbol: String {
        switch self {
        case .fix: "checkmark.circle"
        case .polish: "sparkles"
        case .rewrite: "pencil.line"
        case .reimagine: "wand.and.stars"
        }
    }
}

struct ScopeControl: View {
    @Binding var scope: Scope
    var compact: Bool

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Scope.allCases) { item in
                let selected = item == scope
                Button {
                    scope = item
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: item.symbol).frame(width: 16)
                        if selected || !compact { Text(item.title) }
                    }
                    .font(Theme.controlFontSelected)
                    .fixedSize()
                    .foregroundStyle(selected ? Theme.onAccent : Color.primary.opacity(0.78))
                    .padding(.horizontal, compact ? 7 : 10)
                    .frame(height: 30)
                    .background(selected ? Theme.accent : .clear, in: RoundedRectangle(cornerRadius: Theme.segmentRadius))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Scope \(item.title)")
                .accessibilityAddTraits(selected ? .isSelected : [])
                .help("\(item.rawValue) · \(item.title) — \(item.summary)")
            }
        }
        .padding(3)
        .background(Theme.controlTrack, in: RoundedRectangle(cornerRadius: Theme.controlRadius))
    }
}

struct ToneControl: View {
    @Binding var tone: Tone
    var enabled: Bool
    var compact: Bool

    var body: some View {
        HStack(spacing: 8) {
            if !compact {
                Image(systemName: "waveform").foregroundStyle(Theme.accent)
                    .lineLimit(1).fixedSize()
            }
            Text(enabled ? tone.title : "Unchanged")
                .font(Theme.controlFontSelected)
                .foregroundStyle(enabled ? Color.primary : Color.secondary)
                .frame(minWidth: compact ? 70 : 84, alignment: .leading)
                .fixedSize()

            VStack(spacing: 0) {
                stepButton("chevron.up", delta: 1, label: "More formal")
                stepButton("chevron.down", delta: -1, label: "More casual")
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .frame(height: 34)
        .background(RoundedRectangle(cornerRadius: Theme.controlRadius).fill(Theme.controlTrack))
        .opacity(enabled ? 1 : 0.55)
        .help(enabled ? "Tone: ↑ / ↓" : "Tone doesn't apply to Fix")
        .accessibilityElement(children: .contain)
        .accessibilityLabel(enabled ? "Tone \(tone.title)" : "Tone unchanged")
    }

    private func stepButton(_ symbol: String, delta: Int, label: String) -> some View {
        Button {
            withAnimation(.easeOut(duration: 0.15)) { tone = tone.shifted(by: delta) }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .bold))
                .frame(width: 24, height: 16)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }
}

struct Keycap: View {
    let key: String
    var dimmed = false

    var body: some View {
        Text(key)
            .font(Theme.keycapFont)
            .padding(.horizontal, 5)
            .frame(minWidth: 20, minHeight: 18)
            .background(RoundedRectangle(cornerRadius: Theme.keycapRadius).fill(Theme.keycap))
            .opacity(dimmed ? 0.5 : 1)
    }
}

/// A keycap followed by an optional label, e.g. "⌘R Retry".
struct KeyHint: View {
    let key: String
    var label: String?
    var dimmed = false
    var active = false

    var body: some View {
        HStack(spacing: 5) {
            Keycap(key: key, dimmed: dimmed)
            if let label {
                Text(label)
                    .foregroundStyle(active ? Theme.accent : (dimmed ? Color.secondary.opacity(0.6) : Color.secondary))
                    .fontWeight(active ? .semibold : .regular)
            }
        }
        .font(Theme.footerFont)
    }
}

struct AccentButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(isEnabled ? Theme.onAccent : Color.secondary.opacity(0.7))
            .padding(.horizontal, 12)
            .frame(height: 28)
            .background(
                RoundedRectangle(cornerRadius: Theme.buttonRadius)
                    .fill(isEnabled ? Theme.accent : Theme.disabledFill)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .padding(.horizontal, 12)
            .frame(height: 28)
            .background(RoundedRectangle(cornerRadius: Theme.buttonRadius).fill(Theme.selectedSegment))
            .overlay(RoundedRectangle(cornerRadius: Theme.buttonRadius).stroke(Theme.panelBorder))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// Three pulsing accent dots for "Buffing…".
struct PulsingDots: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 15)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 3) {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .fill(Theme.accent)
                        .frame(width: 5, height: 5)
                        .opacity(0.35 + 0.65 * max(0, sin((t * 4) - Double(i) * 0.7)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
