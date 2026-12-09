import AppKit
import Combine
import Carbon.HIToolbox
import OSLog
import SwiftUI

let panelLog = Logger(subsystem: "dev.redraft.Redraft", category: "panel")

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
    private var outsideClickMonitor: Any?
    private var appSwitchObserver: NSObjectProtocol?

    var isVisible: Bool { panel?.isVisible ?? false }

    func show(_ session: RewriteSession) {
        close("replaced by new session")
        self.session = session

        let size = Self.size(for: session)
        let panel = RewritePanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        // Borderless and transparent: the SwiftUI view draws the rounded panel, the window draws the shadow.
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.becomesKeyOnlyIfNeeded = false
        panel.delegate = self
        let hosting = NSHostingView(rootView: RewriteView(session: session))
        hosting.sizingOptions = [] // keep our frame; don't resize to SwiftUI's ideal size
        panel.contentView = hosting
        panel.setContentSize(size)
        panel.setFrameOrigin(origin(for: panel.frame.size))

        self.panel = panel
        // Non-activating: the panel takes keyboard focus without activating Redraft, so it works even
        // when macOS declines to switch apps, and the source app keeps its selection and focus.
        panel.alphaValue = 0
        panel.makeKeyAndOrderFront(nil)
        panel.invalidateShadow()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            panel.animator().alphaValue = 1
        }
        installKeyMonitor()
        installDismissTriggers()
        // An error card needs more room than the compact one-liner layout.
        // @Published emits before the value changes, so resize on the next turn of the run loop.
        phaseObserver = session.$phase.receive(on: RunLoop.main).sink { [weak self] phase in
            guard case .failed = phase, let panel = self?.panel, panel.frame.height < Theme.panelSizeError.height else { return }
            var frame = panel.frame
            let grow = Theme.panelSizeError.height - frame.height
            frame.origin.y -= grow
            frame.size.height += grow
            panel.setFrame(frame, display: true, animate: true)
        }
    }

    /// Message states are small and centred; one-liners get the compact layout; long text gets more room.
    static func size(for session: RewriteSession) -> CGSize {
        if !session.hasSelection || !session.isConfigured { return Theme.panelSizeMessage }
        if session.isShortText { return Theme.panelSizeCompact }
        if session.isLongText { return Theme.panelSizeLong }
        return Theme.panelSize
    }

    private var phaseObserver: AnyCancellable?

    func close(_ reason: String = "unspecified", file: String = #fileID, line: Int = #line) {
        if panel != nil { panelLog.notice("close: \(reason, privacy: .public) (\(file, privacy: .public):\(line))") }
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        if let outsideClickMonitor { NSEvent.removeMonitor(outsideClickMonitor) }
        outsideClickMonitor = nil
        if let appSwitchObserver { NSWorkspace.shared.notificationCenter.removeObserver(appSwitchObserver) }
        appSwitchObserver = nil
        session?.cancel()
        session = nil
        phaseObserver = nil
        panel?.delegate = nil
        panel?.orderOut(nil)
        panel = nil
    }

    /// Dismiss like Spotlight: on a click in another app, or when the user switches apps.
    /// (Deliberately not on "resigned key": focus can flicker without the user doing anything.)
    private func installDismissTriggers() {
        // Global monitors only see events for other apps, so clicks inside our panel never arrive here.
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { _ in
            Task { @MainActor in PanelController.shared.close("clicked outside") }
        }
        let sourcePID = session?.sourceApp?.processIdentifier
        appSwitchObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            let pid = app?.processIdentifier
            // Ignore the source app (we re-activate it ourselves) and Redraft itself.
            guard pid != sourcePID, pid != NSRunningApplication.current.processIdentifier else { return }
            Task { @MainActor in PanelController.shared.close("switched to another app") }
        }
    }

    func windowWillClose(_ notification: Notification) {
        if let session { RedraftController.shared.dismiss(session, reason: "window closed") }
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
            RedraftController.shared.dismiss(session, reason: "escape")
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
            RedraftController.shared.dismiss(session, reason: "open settings")
            SettingsWindowController.shared.show()
            return true
        default:
            return false
        }
    }
}
