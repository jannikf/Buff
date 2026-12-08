import AppKit
import Carbon.HIToolbox
import SwiftUI

final class RewritePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// Owns the floating panel and its keyboard handling.
@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    static let shared = PanelController()

    private var panel: RewritePanel?
    private var session: RewriteSession?
    private var keyMonitor: Any?

    var isVisible: Bool { panel?.isVisible ?? false }

    func show(_ session: RewriteSession) {
        close()
        self.session = session

        let panel = RewritePanel(
            contentRect: NSRect(x: 0, y: 0, width: Theme.panelSize.width, height: Theme.panelSize.height),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.minSize = NSSize(width: 420, height: 240)
        panel.standardWindowButton(.miniaturizeButton)?.isHidden = true
        panel.standardWindowButton(.zoomButton)?.isHidden = true
        panel.delegate = self
        panel.contentView = NSHostingView(rootView: RewriteView(session: session))
        panel.setFrameOrigin(origin(for: panel.frame.size))

        self.panel = panel
        NSApp.activate()
        panel.makeKeyAndOrderFront(nil)
        installKeyMonitor()
    }

    func close() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        session?.cancel()
        session = nil
        panel?.delegate = nil
        panel?.orderOut(nil)
        panel = nil
    }

    override init() {
        super.init()
        // Clicking into another app dismisses the panel, like Spotlight.
        NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    func windowWillClose(_ notification: Notification) {
        if let session { RedraftController.shared.dismiss(session) }
    }

    /// Near the mouse, clamped to the visible frame of the screen it's on.
    private func origin(for size: NSSize) -> NSPoint {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return .zero }
        var x = mouse.x - size.width / 2
        var y = mouse.y - size.height - 16
        if y < visible.minY { y = mouse.y + 16 }
        x = min(max(x, visible.minX + 8), visible.maxX - size.width - 8)
        y = min(max(y, visible.minY + 8), visible.maxY - size.height - 8)
        return NSPoint(x: x, y: y)
    }

    private func installKeyMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let panel = self.panel, event.window === panel, let session = self.session else {
                return event
            }
            return self.handle(event, session: session) ? nil : event
        }
    }

    /// Returns true when the key was consumed.
    private func handle(_ event: NSEvent, session: RewriteSession) -> Bool {
        let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            .subtracting([.function, .numericPad, .capsLock])
        let command = mods == .command
        let plain = mods.isEmpty

        switch Int(event.keyCode) {
        case kVK_Return where plain, kVK_ANSI_KeypadEnter where plain:
            RedraftController.shared.accept(session)
            return true
        case kVK_Escape:
            RedraftController.shared.dismiss(session)
            return true
        case kVK_LeftArrow where plain:
            session.scope = session.scope.shifted(by: -1)
            return true
        case kVK_RightArrow where plain:
            session.scope = session.scope.shifted(by: 1)
            return true
        case kVK_UpArrow where plain:
            if session.scope.allowsTone { session.tone = session.tone.shifted(by: 1) }
            return true
        case kVK_DownArrow where plain:
            if session.scope.allowsTone { session.tone = session.tone.shifted(by: -1) }
            return true
        case kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4:
            guard plain, let n = Int(event.charactersIgnoringModifiers ?? ""), let scope = Scope(rawValue: n) else {
                return false
            }
            session.scope = scope
            return true
        case kVK_ANSI_C where command:
            RedraftController.shared.copy(session)
            return true
        case kVK_ANSI_R where command:
            session.regenerate()
            return true
        case kVK_ANSI_D where command:
            session.showDiff.toggle()
            return true
        case kVK_ANSI_Comma where command:
            RedraftController.shared.dismiss(session)
            SettingsWindowController.shared.show()
            return true
        default:
            return false
        }
    }
}
