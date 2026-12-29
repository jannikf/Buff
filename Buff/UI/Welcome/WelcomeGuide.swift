import AppKit
import SwiftUI

/// Progress through the guide shown on the first launch.
@MainActor
final class WelcomeGuide: ObservableObject {
    enum Step: Int, CaseIterable {
        case welcome, access, provider, tryIt
    }

    enum Key {
        static let finished = "welcomeFinished"
        static let step = "welcomeStep"
    }

    private let defaults: UserDefaults

    @Published var step: Step = .welcome {
        didSet { defaults.set(step.rawValue, forKey: Key.step) }
    }
    /// Set when a rewrite has been pasted, in the guide or in any other app.
    @Published var hasRewritten = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var isFinished: Bool { defaults.bool(forKey: Key.finished) }

    func finish() { defaults.set(true, forKey: Key.finished) }

    /// Where to open the guide at launch, or nil if it isn't needed.
    func stepAtLaunch(trusted: Bool, configured: Bool) -> Step? {
        let saved = (defaults.object(forKey: Key.step) as? Int).flatMap(Step.init)
        return Self.stepAtLaunch(finished: isFinished, saved: saved, trusted: trusted, configured: configured)
    }

    /// People who already use Buff don't get the guide. If Buff quits halfway, as macOS can make it
    /// do when it grants access, the guide continues with the first thing that's missing.
    nonisolated static func stepAtLaunch(finished: Bool, saved: Step?, trusted: Bool, configured: Bool) -> Step? {
        if finished { return nil }
        guard let saved else { return trusted && configured ? nil : .welcome }
        if saved == .welcome { return .welcome }
        if !trusted { return .access }
        return configured ? .tryIt : .provider
    }
}

@MainActor
final class WelcomeWindowController {
    static let shared = WelcomeWindowController()

    let guide = WelcomeGuide()
    private var window: NSWindow?

    var isVisible: Bool { window?.isVisible ?? false }

    func show(step: WelcomeGuide.Step) {
        guide.step = step
        if window == nil {
            let root = WelcomeView(guide: guide).environmentObject(AppSettings.shared)
            let window = NSWindow(contentViewController: NSHostingController(rootView: root))
            window.title = "Welcome to Buff"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        bringToFront()
    }

    func bringToFront() {
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
        // macOS can decline to switch apps, for example while System Settings is in front.
        window?.orderFrontRegardless()
    }

    func finish() {
        guide.finish()
        guide.hasRewritten = false
        window?.close()
        // A fresh view next time, without the old connection test and sample text.
        window = nil
    }
}
