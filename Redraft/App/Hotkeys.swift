import Foundation
import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    /// Main shortcut: Hyper (⌃⌥⇧⌘) + A, using the default Scope and Tone.
    static let redraft = Self("redraft", default: .init(.a, modifiers: [.command, .option, .control, .shift]))

    static func preset(_ id: UUID) -> Self { Self("preset.\(id.uuidString)") }
}

@MainActor
enum Hotkeys {
    static func registerAll() {
        KeyboardShortcuts.removeAllHandlers()
        KeyboardShortcuts.onKeyDown(for: .redraft) {
            RedraftController.shared.trigger(presetID: nil)
        }
        for preset in AppSettings.shared.presets {
            let id = preset.id
            KeyboardShortcuts.onKeyDown(for: .preset(id)) {
                RedraftController.shared.trigger(presetID: id)
            }
        }
    }
}
