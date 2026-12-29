import KeyboardShortcuts
import SwiftUI

@main
struct BuffApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @ObservedObject private var settings = AppSettings.shared

    var body: some Scene {
        MenuBarExtra("Buff", image: "BuffMenu") {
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
        Updater.shared.start()

        if CommandLine.arguments.contains("--dark") { NSApp.appearance = NSAppearance(named: .darkAqua) }
        if let i = CommandLine.arguments.firstIndex(of: "--settings") {
            let name = CommandLine.arguments.dropFirst(i + 1).first ?? "provider"
            let tabs: [String: SettingsTab] = ["general": .general, "provider": .provider, "style": .style, "presets": .presets]
            SettingsWindowController.shared.show(tab: tabs[name] ?? .provider)
            return
        }
        if let i = CommandLine.arguments.firstIndex(of: "--demo-panel") {
            let next = CommandLine.arguments.dropFirst(i + 1).first
            BuffController.shared.showDemo(next.map { $0.hasPrefix("-") ? "default" : $0 } ?? "default")
            return
        }

        if let i = CommandLine.arguments.firstIndex(of: "--welcome") {
            let step = CommandLine.arguments.dropFirst(i + 1).first.flatMap { Int($0) }.flatMap(WelcomeGuide.Step.init)
            WelcomeWindowController.shared.show(step: step ?? .welcome)
            return
        }

        if let step = WelcomeWindowController.shared.guide.stepAtLaunch(
            trusted: Permissions.isTrusted, configured: settings.configurationProblem == nil
        ) {
            WelcomeWindowController.shared.show(step: step)
        } else if !Permissions.isTrusted {
            SettingsWindowController.shared.show(tab: .general)
        } else if settings.configurationProblem != nil {
            SettingsWindowController.shared.show(tab: .provider)
        }
    }
}

private struct MenuBarContent: View {
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        Button("Buff Selection", systemImage: "pencil.line") {
            // Give the menu time to close so focus is back in the source app.
            BuffController.shared.trigger(presetID: nil, delay: 0.2)
        }
        .globalKeyboardShortcut(.buff)

        if !settings.presets.isEmpty {
            Menu("Presets") {
                ForEach(settings.presets) { preset in
                    Button(preset.name, systemImage: preset.scope.symbol) {
                        BuffController.shared.trigger(presetID: preset.id, delay: 0.2)
                    }
                    .globalKeyboardShortcut(.preset(preset.id))
                }
            }
        }

        Divider()

        if !Permissions.isTrusted {
            Button("Grant Accessibility Access…", systemImage: "hand.raised") {
                Permissions.prompt()
                SettingsWindowController.shared.show(tab: .general)
            }
        }
        Button("Settings…", systemImage: "gearshape") { SettingsWindowController.shared.show() }
            .keyboardShortcut(",")
        Button("Welcome Guide…", systemImage: "hand.wave") { WelcomeWindowController.shared.show(step: .welcome) }
        Button("Check for Updates…", systemImage: "arrow.triangle.2.circlepath") {
            Updater.shared.check(userInitiated: true)
        }

        Divider()

        Button("Quit \(Updater.appName)") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
