import AppKit
import SwiftUI

enum SettingsTab: Hashable, CaseIterable {
    case general, provider, style, presets
}

@MainActor
final class SettingsNavigation: ObservableObject {
    @Published var tab: SettingsTab = .general
}

/// A plain NSWindow host: SwiftUI's `Settings` scene is unreliable to open from a menu-bar-only app.
@MainActor
final class SettingsWindowController {
    static let shared = SettingsWindowController()

    private var window: NSWindow?
    private let navigation = SettingsNavigation()

    func show(tab: SettingsTab? = nil) {
        if let tab { navigation.tab = tab }
        if window == nil {
            let root = SettingsView()
                .environmentObject(AppSettings.shared)
                .environmentObject(navigation)
            let window = NSWindow(contentViewController: NSHostingController(rootView: root))
            window.title = "Buff Settings"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}
