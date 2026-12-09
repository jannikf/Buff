import AppKit

/// Orchestrates one round trip: capture selection → show panel → paste / copy / cancel.
@MainActor
final class RedraftController {
    static let shared = RedraftController()

    private var isCapturing = false
    private let settings = AppSettings.shared

    func trigger(presetID: UUID?, delay: TimeInterval = 0) {
        guard !isCapturing else { return }
        isCapturing = true
        Task {
            defer { isCapturing = false }
            if delay > 0 { try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000)) }

            guard Permissions.isTrusted else {
                Permissions.prompt()
                SettingsWindowController.shared.show(tab: .general)
                return
            }

            PanelController.shared.close("new trigger")
            let front = NSWorkspace.shared.frontmostApplication
            let source = front?.processIdentifier == NSRunningApplication.current.processIdentifier ? nil : front
            let selection = await TextCapture.selectedText() ?? ""

            let preset = presetID.flatMap { id in settings.presets.first { $0.id == id } }
            let session = RewriteSession(
                original: selection,
                sourceApp: source,
                scope: preset?.scope ?? settings.defaultScope,
                tone: preset?.tone ?? settings.defaultTone,
                presetName: preset?.name,
                showDiff: settings.showDiffByDefault,
                settings: settings
            )
            PanelController.shared.show(session)
            session.start()
        }
    }

    /// Opens the panel on fixed sample text, skipping selection capture. For development and design work:
    /// `open Redraft.app --args --demo-panel`
    func showDemo() {
        let session = RewriteSession(
            original: "hej allesammen, jeg ville bare lige sige at mødet er rykket til fredag kl 10 , husk at tage jeres noter med",
            sourceApp: nil,
            scope: settings.defaultScope,
            tone: settings.defaultTone,
            presetName: "Demo",
            showDiff: settings.showDiffByDefault,
            settings: settings
        )
        PanelController.shared.show(session)
        session.start()
    }

    func accept(_ session: RewriteSession) {
        guard let text = session.finalText else { return }
        PanelController.shared.close("accept")
        let restore = settings.restoreClipboard
        Task { await TextCapture.paste(text, into: session.sourceApp, restoreClipboard: restore) }
    }

    func copy(_ session: RewriteSession) {
        guard let text = session.finalText else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        dismiss(session, reason: "copy")
    }

    func dismiss(_ session: RewriteSession, reason: String) {
        session.cancel()
        PanelController.shared.close(reason)
        Task { await TextCapture.activate(session.sourceApp) }
    }
}
