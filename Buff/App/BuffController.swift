import AppKit

/// Orchestrates one round trip: capture selection → show panel → paste / copy / cancel.
@MainActor
final class BuffController {
    static let shared = BuffController()

    private var isCapturing = false
    private let settings = AppSettings.shared

    func trigger(presetID: UUID?, delay: TimeInterval = 0) {
        guard !isCapturing else { return }
        isCapturing = true
        Task {
            defer { isCapturing = false }
            if delay > 0 { try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000)) }

            guard Permissions.isTrusted else {
                if WelcomeWindowController.shared.isVisible {
                    WelcomeWindowController.shared.show(step: .access)
                    return
                }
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

            // In the background, for the next rewrite. At most once an hour.
            if settings.followsRecommendation { Task { await ModelCatalog.shared.refreshIfNeeded() } }
        }
    }

    /// Opens the panel on sample text, skipping selection capture. For development and design work:
    /// `open Buff.app --args --demo-panel [default|short|long|fix|rewrite|empty|error] [--dark]`
    func showDemo(_ variant: String) {
        typealias Demo = (text: String, scope: Scope, tone: Tone, diff: Bool, preset: String?)
        let demos: [String: Demo] = [
            "default": ("hej allesammen, jeg ville bare lige sige at mødet er rykket til fredag kl 10 , husk at tage jeres noter med",
                        .polish, .natural, false, "Demo"),
            "short": ("sounds good see u at 3", .polish, .casual, false, nil),
            "long": ("hi anna thanks for the draft contract, ive read it and mostly its fine but theres a few things, the notice "
                     + "period says 30 days in one place and 60 in another, also the price adjustment thing has no cap which "
                     + "worries me a bit, and the data processing part points to an appendix that wasnt attached. can you send a "
                     + "new version by thursday, happy to jump on a call if easier. best jonas\n\n\n\n",
                     .reimagine, .professional, false, nil),
            "fix": ("hi all, just a quick note that the the meeting have moved to friday at 10. please bring you're notes",
                    .fix, .natural, true, "Quick fix"),
            "rewrite": ("hey so i looked at the numbers again and i think we should probably push the launch back a week or so, "
                        + "because the onboarding flow still isn't really ready and support is going to get slammed if we ship it like this.",
                        .rewrite, .professional, true, nil),
            "empty": ("", .polish, .natural, false, nil),
            "error": ("this text will fail on purpose", .polish, .professional, false, nil),
        ]
        let demo = demos[variant] ?? demos["default"]!
        let session = RewriteSession(
            original: demo.text,
            sourceApp: nil,
            scope: demo.scope,
            tone: demo.tone,
            presetName: demo.preset,
            showDiff: demo.diff,
            settings: settings
        )
        PanelController.shared.show(session)
        if variant == "error" {
            session.showFailureForDemo("Your account may be out of credits (HTTP 402).")
        } else {
            session.start()
        }
    }

    func accept(_ session: RewriteSession) {
        guard let text = session.finalText else { return }
        PanelController.shared.close("accept")
        WelcomeWindowController.shared.guide.hasRewritten = true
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
