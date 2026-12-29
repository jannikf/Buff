import KeyboardShortcuts
import SwiftUI

struct WelcomeView: View {
    @ObservedObject var guide: WelcomeGuide
    @EnvironmentObject private var settings: AppSettings
    @StateObject private var connection = ConnectionTest()
    @State private var trusted = Permissions.isTrusted

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var connected: Bool {
        if case .success = connection.state { return true }
        return false
    }

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch guide.step {
                case .welcome: IntroStep()
                case .access: AccessStep(trusted: trusted)
                case .provider: ProviderStep(connection: connection)
                case .tryIt: TryStep(guide: guide, trusted: trusted)
                }
            }
            .padding(.horizontal, 44)
            .padding(.top, 30)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            progress.padding(.bottom, 16)
            Divider().overlay(Theme.divider)
            footer
        }
        .background(Theme.panelBackground)
        .tint(Theme.accent)
        .frame(width: 560, height: 520)
        .onReceive(timer) { _ in
            let now = Permissions.isTrusted
            // System Settings covers the guide, so come back once access is granted.
            if now, !trusted, guide.step == .access { WelcomeWindowController.shared.bringToFront() }
            trusted = now
        }
    }

    // MARK: Footer

    private var progress: some View {
        HStack(spacing: 7) {
            ForEach(WelcomeGuide.Step.allCases, id: \.self) { step in
                Circle()
                    .fill(step == guide.step ? Theme.accent : Theme.keycap)
                    .frame(width: 7, height: 7)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Step \(guide.step.rawValue + 1) of \(WelcomeGuide.Step.allCases.count)")
    }

    private var footer: some View {
        HStack(spacing: 10) {
            if guide.step != .welcome {
                Button("Back") { move(by: -1) }.buttonStyle(SecondaryButtonStyle())
            }
            Spacer()
            if canSkip {
                Button("Skip for Now") { move(by: 1) }.buttonStyle(SecondaryButtonStyle())
            }
            primaryButton
        }
        .padding(.horizontal, 20)
        .frame(height: 60)
    }

    private var canSkip: Bool {
        switch guide.step {
        case .welcome, .tryIt: false
        case .access: !trusted
        case .provider: !connected
        }
    }

    @ViewBuilder private var primaryButton: some View {
        switch guide.step {
        case .welcome:
            primary("Get Started") { move(by: 1) }
        case .access where !trusted:
            primary("Open System Settings") {
                // The prompt adds Buff to the list.
                Permissions.prompt()
                Permissions.openSystemSettings()
            }
        case .provider where !connected:
            primary("Connect") { connection.run(settings) }
                .disabled(connection.state == .running || settings.configurationProblem != nil)
        case .access, .provider:
            primary("Continue") { move(by: 1) }
        case .tryIt:
            // No Return key here: it belongs to the text field and the rewrite panel.
            Button("Done") { WelcomeWindowController.shared.finish() }.buttonStyle(AccentButtonStyle())
        }
    }

    private func primary(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(AccentButtonStyle())
            .keyboardShortcut(.defaultAction)
    }

    private func move(by offset: Int) {
        if let step = WelcomeGuide.Step(rawValue: guide.step.rawValue + offset) { guide.step = step }
    }
}

// MARK: - Steps

private struct StepHeader: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 24, weight: .medium))
                .frame(width: 54, height: 54)
                .background(Theme.controlTrack, in: Circle())
                .foregroundStyle(Theme.accent)
                .padding(.bottom, 4)
                .accessibilityHidden(true)
            Text(title).font(.system(size: 22, weight: .bold, design: .rounded))
            Text(detail)
                .font(.system(size: 13.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 20)
    }
}

/// The rounded box that holds each step's content.
private struct Card<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.selectedSegment, in: RoundedRectangle(cornerRadius: Theme.controlRadius))
            .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius).stroke(Theme.panelBorder))
    }
}

private struct IntroStep: View {
    var body: some View {
        VStack(spacing: 0) {
            BuffMark(size: 104)
            Text("Your words, in better shape")
                .font(.system(size: 25, weight: .bold, design: .rounded))
                .padding(.top, 8)
            Text("Buff rewrites text in any app on your Mac.")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .padding(.top, 6)
                .padding(.bottom, 24)
            VStack(alignment: .leading, spacing: 16) {
                row("selection.pin.in.out", "Select some text", "In Mail, Slack, Notes, your browser or anywhere else.")
                row("keyboard", "Press your shortcut", "A better version appears next to it.")
                row("return", "Press Return to use it", "Nothing changes until you do.")
            }
            Text("Setting up takes a few minutes.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top, 24)
        }
    }

    private func row(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 34, height: 34)
                .background(Theme.controlTrack, in: Circle())
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 14, weight: .semibold))
                Text(detail).font(.system(size: 12.5)).foregroundStyle(.secondary)
            }
        }
    }
}

private struct AccessStep: View {
    let trusted: Bool

    var body: some View {
        VStack(spacing: 0) {
            StepHeader(
                symbol: "hand.raised",
                title: "Let Buff work in your apps",
                detail: "Buff needs Accessibility access to read the text you select and paste the new version. "
                    + "It only looks when you press your shortcut."
            )
            Card {
                if trusted {
                    Label("Access granted. You’re all set here.", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Theme.afterLabel)
                        .font(.system(size: 14, weight: .medium))
                } else {
                    instruction(1, "Click **Open System Settings** below.")
                    instruction(2, "Find **\(Updater.appName)** in the list and turn it on.")
                    instruction(3, "Come back here. Buff notices by itself.")
                }
            }
            if !trusted {
                Text("Already on, but nothing happens? Select \(Updater.appName) in the list, remove it with the − button and click Open System Settings again.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)
            }
        }
    }

    private func instruction(_ number: Int, _ text: LocalizedStringKey) -> some View {
        HStack(spacing: 10) {
            Keycap(key: "\(number)")
            Text(text).font(.system(size: 13.5))
        }
    }
}

private struct ProviderStep: View {
    @ObservedObject var connection: ConnectionTest
    @EnvironmentObject private var settings: AppSettings
    @State private var apiKey = ""

    private var provider: ProviderKind { settings.provider }

    /// The ones that only need a key. Local and custom servers are set up in Settings.
    private var choices: [ProviderKind] {
        ProviderKind.allCases.filter { $0.requiresKey || $0 == provider }
    }

    var body: some View {
        VStack(spacing: 0) {
            StepHeader(
                symbol: "network",
                title: "Connect an AI service",
                detail: "Buff sends the text you select to a service you choose. You pay the service directly for what you use."
            )
            Card {
                Picker("Service", selection: $settings.provider) {
                    ForEach(choices) { Text($0.displayName).tag($0) }
                }
                if provider == .openRouter {
                    Text("A good choice if you’re not sure: one account gives you models from many companies.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if provider.showsKeyField {
                    SecureField("API key", text: $apiKey, prompt: Text("Paste your API key"))
                        .textFieldStyle(.roundedBorder)
                        .labelsHidden()
                        .onChange(of: apiKey) { _, new in
                            guard new != settings.apiKey(for: provider) else { return }
                            settings.setAPIKey(new, for: provider)
                            connection.reset()
                        }
                }
                if let url = provider.keyPageURL {
                    HStack(alignment: .firstTextBaseline) {
                        Link("Get a key from \(provider.displayName)", destination: url)
                            .font(.system(size: 12.5, weight: .medium))
                        Spacer()
                        Text("Stored in your Mac’s Keychain").font(.caption).foregroundStyle(.secondary)
                    }
                }
                status
            }
            Button("Use a model on your Mac or another service…") {
                SettingsWindowController.shared.show(tab: .provider)
            }
            .buttonStyle(.link)
            .font(.system(size: 12.5))
            .padding(.top, 14)
        }
        .onAppear { apiKey = settings.apiKey(for: provider) }
        .onChange(of: settings.provider) { _, new in
            apiKey = settings.apiKey(for: new)
            connection.reset()
        }
    }

    @ViewBuilder private var status: some View {
        switch connection.state {
        case .idle:
            EmptyView()
        case .running:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Trying a short rewrite…").foregroundStyle(.secondary)
            }
        case .success:
            Label("Connected. It works.", systemImage: "checkmark.circle.fill")
                .foregroundStyle(Theme.afterLabel)
                .fontWeight(.medium)
        case .failure(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(Theme.removedForeground)
                .lineLimit(3)
                .textSelection(.enabled)
        }
    }
}

private struct TryStep: View {
    @ObservedObject var guide: WelcomeGuide
    let trusted: Bool
    @EnvironmentObject private var settings: AppSettings
    @State private var keys = Hotkeys.mainKeys

    private static let sample = "hi sam, just wanted to say the meeting have moved to friday at 10, hope thats ok for you"

    var body: some View {
        if !trusted {
            missing("hand.raised", "Buff needs Accessibility access before you can try it.", back: .access)
        } else if let problem = settings.configurationProblem {
            missing("network", problem.replacingOccurrences(of: " in Settings", with: ""), back: .provider)
        } else {
            VStack(spacing: 0) {
                StepHeader(
                    symbol: guide.hasRewritten ? "checkmark" : "pencil.line",
                    title: guide.hasRewritten ? "That’s all there is to it" : "Try it",
                    detail: guide.hasRewritten
                        ? "It works the same way in your other apps."
                        : "The text below is already selected. Press the shortcut, then Return to use the new version."
                )
                SampleEditor(text: Self.sample)
                    .frame(height: 74)
                    .background(Theme.selectedSegment, in: RoundedRectangle(cornerRadius: Theme.controlRadius))
                    .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius).stroke(Theme.panelBorder))
                HStack(spacing: 5) {
                    if keys.isEmpty {
                        Text("Choose a shortcut first.").foregroundStyle(.secondary)
                    } else {
                        Text("Press").foregroundStyle(.secondary)
                        ForEach(keys, id: \.self) { Keycap(key: $0) }
                    }
                    Spacer()
                    Text("Change it:").foregroundStyle(.secondary)
                    KeyboardShortcuts.Recorder(for: .buff) { _ in keys = Hotkeys.mainKeys }
                }
                .font(.system(size: 12.5))
                .padding(.vertical, 14)
                Card {
                    HStack(spacing: 12) {
                        Image("BuffMenu")
                            .frame(width: 34, height: 34)
                            .background(Theme.controlTrack, in: Circle())
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Buff lives in the menu bar").font(.system(size: 13.5, weight: .semibold))
                            Text("Look for this icon at the top of your screen to open Settings.")
                                .font(.system(size: 12.5)).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private func missing(_ symbol: String, _ text: String, back step: WelcomeGuide.Step) -> some View {
        VStack(spacing: 0) {
            StepHeader(symbol: symbol, title: "Almost there", detail: text)
            Button("Go Back and Finish") { guide.step = step }.buttonStyle(SecondaryButtonStyle())
            Text("You can also do it later. Click Buff in the menu bar and choose Welcome Guide.")
                .font(.caption).foregroundStyle(.secondary).padding(.top, 16)
        }
    }
}

/// An editable text box that starts with everything selected, which TextEditor can't do on macOS 14.
private struct SampleEditor: NSViewRepresentable {
    let text: String

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        if let view = scroll.documentView as? NSTextView {
            view.string = text
            view.font = .systemFont(ofSize: 14)
            view.textColor = .labelColor
            view.drawsBackground = false
            view.isRichText = false
            view.allowsUndo = true
            view.isContinuousSpellCheckingEnabled = false
            view.textContainerInset = NSSize(width: 8, height: 10)
            view.setAccessibilityLabel("Text to try Buff on")
            // Once it's in the window.
            DispatchQueue.main.async {
                view.window?.makeFirstResponder(view)
                view.selectAll(nil)
            }
        }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {}
}
