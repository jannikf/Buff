import KeyboardShortcuts
import SwiftUI

@main
struct RedraftApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @ObservedObject private var settings = AppSettings.shared

    var body: some Scene {
        MenuBarExtra("Redraft", systemImage: "pencil.line") {
            MenuBarContent()
                .environmentObject(settings)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    @MainActor
    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !Self.isRunningTests else { return }
        let settings = AppSettings.shared
        settings.onPresetsChanged = { Hotkeys.registerAll() }
        Hotkeys.registerAll()

        if let i = CommandLine.arguments.firstIndex(of: "--settings") {
            let name = CommandLine.arguments.dropFirst(i + 1).first ?? "provider"
            let tabs: [String: SettingsTab] = ["general": .general, "provider": .provider, "style": .style, "presets": .presets]
            SettingsWindowController.shared.show(tab: tabs[name] ?? .provider)
            return
        }
        if CommandLine.arguments.contains("--dark") { NSApp.appearance = NSAppearance(named: .darkAqua) }
        if let i = CommandLine.arguments.firstIndex(of: "--demo-panel") {
            let next = CommandLine.arguments.dropFirst(i + 1).first
            RedraftController.shared.showDemo(next.map { $0.hasPrefix("-") ? "default" : $0 } ?? "default")
            return
        }

        if !Permissions.isTrusted {
            SettingsWindowController.shared.show(tab: .general)
        } else if settings.configurationProblem != nil {
            SettingsWindowController.shared.show(tab: .provider)
        }
    }
}

private struct MenuBarContent: View {
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        Button("Redraft Selection") {
            // Give the menu time to close so focus is back in the source app.
            RedraftController.shared.trigger(presetID: nil, delay: 0.2)
        }
        .globalKeyboardShortcut(.redraft)

        if !settings.presets.isEmpty {
            Menu("Presets") {
                ForEach(settings.presets) { preset in
                    Button(preset.name) {
                        RedraftController.shared.trigger(presetID: preset.id, delay: 0.2)
                    }
                    .globalKeyboardShortcut(.preset(preset.id))
                }
            }
        }

        Divider()

        if !Permissions.isTrusted {
            Button("Grant Accessibility Access…") {
                Permissions.prompt()
                SettingsWindowController.shared.show(tab: .general)
            }
        }
        Button("Settings…") { SettingsWindowController.shared.show() }
            .keyboardShortcut(",")

        Divider()

        Button("Quit Redraft") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
