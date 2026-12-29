import AppKit
import ApplicationServices

/// Reads the current selection in the frontmost app and pastes text back into it.
@MainActor
enum TextCapture {
    /// Marks our temporary clipboard writes so clipboard managers skip them (nspasteboard.org).
    private static let transientType = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")

    /// The text box in one of Buff's own windows that the selection came from, such as the welcome
    /// guide. Buff can read and change that directly.
    private static weak var ownTextView: NSTextView?

    static func ownSelection(in window: NSWindow?) -> String? {
        ownTextView = nil
        // Not text fields, where a field editor could hold an API key.
        guard let view = window?.firstResponder as? NSTextView, view.isEditable, !view.isFieldEditor else { return nil }
        ownTextView = view
        return (view.string as NSString).substring(with: view.selectedRange())
    }

    /// Accessibility first (leaves the clipboard alone), then a simulated ⌘C.
    static func selectedText() async -> String? {
        if let text = ownSelection(in: NSApp.isActive ? NSApp.keyWindow : nil) { return text }
        if let text = accessibilitySelection(), !text.isEmpty { return text }
        return await copySelection()
    }

    static func accessibilitySelection() -> String? {
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.25)
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() else { return nil }
        let element = focused as! AXUIElement // swiftlint:disable:this force_cast
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextAttribute as CFString, &value) == .success else {
            return nil
        }
        return value as? String
    }

    static func copySelection() async -> String? {
        let pasteboard = NSPasteboard.general
        let snapshot = PasteboardSnapshot.take(pasteboard)
        let before = pasteboard.changeCount

        await KeyEvents.waitForModifiersReleased(timeout: 0.6)
        KeyEvents.copy()

        var text: String?
        for _ in 0..<50 { // up to ~750 ms
            try? await Task.sleep(nanoseconds: 15_000_000)
            guard pasteboard.changeCount != before else { continue }
            // The app may clear the pasteboard a moment before writing the string.
            for _ in 0..<5 {
                if let s = pasteboard.string(forType: .string) { text = s; break }
                try? await Task.sleep(nanoseconds: 15_000_000)
            }
            break
        }
        if pasteboard.changeCount != before { snapshot.restore(to: pasteboard) }
        return text
    }

    /// Puts `text` on the clipboard, brings `app` back to the front and sends ⌘V.
    static func paste(_ text: String, into app: NSRunningApplication?, restoreClipboard: Bool) async {
        if app == nil, let view = ownTextView {
            view.insertText(text, replacementRange: view.selectedRange())
            return
        }
        let pasteboard = NSPasteboard.general
        let snapshot = restoreClipboard ? PasteboardSnapshot.take(pasteboard) : nil

        pasteboard.clearContents()
        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        if restoreClipboard { item.setData(Data(), forType: transientType) }
        pasteboard.writeObjects([item])
        let ourChange = pasteboard.changeCount

        await activate(app)
        await KeyEvents.waitForModifiersReleased(timeout: 0.5)
        KeyEvents.paste()

        if let snapshot {
            // Give the target app time to read the pasteboard before we put the old contents back.
            try? await Task.sleep(nanoseconds: 600_000_000)
            if pasteboard.changeCount == ourChange { snapshot.restore(to: pasteboard) }
        }
    }

    static func activate(_ app: NSRunningApplication?) async {
        guard let app, !app.isTerminated else { return }
        app.activate()
        for _ in 0..<40 where NSWorkspace.shared.frontmostApplication?.processIdentifier != app.processIdentifier {
            try? await Task.sleep(nanoseconds: 15_000_000)
        }
        // Let the app restore its key window and text focus.
        try? await Task.sleep(nanoseconds: 80_000_000)
    }
}
