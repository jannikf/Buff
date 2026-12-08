import Foundation

/// How much the AI is allowed to change the text.
enum Scope: Int, CaseIterable, Codable, Identifiable, Sendable {
    case fix = 1
    case polish
    case rewrite
    case reimagine

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .fix: "Fix"
        case .polish: "Polish"
        case .rewrite: "Rewrite"
        case .reimagine: "Reimagine"
        }
    }

    var summary: String {
        switch self {
        case .fix: "Spelling, grammar and punctuation only. Your words stay."
        case .polish: "Also smooths awkward phrasing and word choice. Same structure."
        case .rewrite: "Restructures sentences for clarity and flow. Same meaning."
        case .reimagine: "Free rewrite. May tighten and reorganise substantially."
        }
    }

    /// Tone is ignored at `.fix`: fixing errors should never change register.
    var allowsTone: Bool { self != .fix }

    func shifted(by delta: Int) -> Scope {
        let raw = min(max(rawValue + delta, Scope.fix.rawValue), Scope.reimagine.rawValue)
        return Scope(rawValue: raw) ?? self
    }
}

/// The register the rewritten text should have.
enum Tone: Int, CaseIterable, Codable, Identifiable, Sendable {
    case casual = 0
    case natural
    case professional
    case formal

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .casual: "Casual"
        case .natural: "Natural"
        case .professional: "Professional"
        case .formal: "Formal"
        }
    }

    var summary: String {
        switch self {
        case .casual: "Relaxed and friendly."
        case .natural: "Keeps your current tone."
        case .professional: "Clear and confident, for work."
        case .formal: "Polished, for official correspondence."
        }
    }

    func shifted(by delta: Int) -> Tone {
        let raw = min(max(rawValue + delta, Tone.casual.rawValue), Tone.formal.rawValue)
        return Tone(rawValue: raw) ?? self
    }
}

/// A named Scope × Tone combination, optionally bound to its own global shortcut.
struct Preset: Codable, Identifiable, Hashable, Sendable {
    var id = UUID()
    var name: String
    var scope: Scope
    var tone: Tone

    static let defaults: [Preset] = [
        Preset(name: "Quick fix", scope: .fix, tone: .natural),
        Preset(name: "Work message", scope: .polish, tone: .professional),
        Preset(name: "Formal rewrite", scope: .rewrite, tone: .formal),
    ]
}
