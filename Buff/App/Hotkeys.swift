import Foundation
import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    /// Main shortcut, using the default Scope and Tone. The default is saved on the first launch,
    /// so changing it here only affects new installations.
    static let buff = Self("buff", default: .init(.b, modifiers: [.control, .command]))

    static func preset(_ id: UUID) -> Self { Self("preset.\(id.uuidString)") }
}

@MainActor
enum Hotkeys {
    static func registerAll() {
        KeyboardShortcuts.removeAllHandlers()
        KeyboardShortcuts.onKeyDown(for: .buff) {
            BuffController.shared.trigger(presetID: nil)
        }
        for preset in AppSettings.shared.presets {
            let id = preset.id
            KeyboardShortcuts.onKeyDown(for: .preset(id)) {
                BuffController.shared.trigger(presetID: id)
            }
        }
    }

    /// The main shortcut as separate keys, such as ["⌃", "⌘", "B"]. Empty if there isn't one.
    static var mainKeys: [String] {
        KeyboardShortcuts.getShortcut(for: .buff).map { keys(in: $0.description) } ?? []
    }

    /// "⌃⌘Space" → ["⌃", "⌘", "Space"].
    nonisolated static func keys(in description: String) -> [String] {
        let modifiers = description.prefix { "⌃⌥⇧⌘".contains($0) }
        let key = description.dropFirst(modifiers.count)
        return modifiers.map(String.init) + (key.isEmpty ? [] : [String(key)])
    }
}
