import Combine
import KeyboardShortcuts
import ServiceManagement
import SwiftUI

extension SettingsTab {
    var title: String {
        switch self {
        case .general: "General"
        case .provider: "Provider"
        case .style: "Writing style"
        case .presets: "Presets"
        }
    }

    var symbol: String {
        switch self {
        case .general: "slider.horizontal.3"
        case .provider: "network"
        case .style: "pencil.line"
        case .presets: "square.stack"
        }
    }

    var detail: String {
        switch self {
        case .general: "Control how Buff opens and pastes text."
        case .provider: "Choose where Buff sends your text for rewriting."
        case .style: "Set the defaults for your main shortcut."
        case .presets: "Save a scope and tone together for quick access."
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var navigation: SettingsNavigation

    var body: some View {
        HStack(spacing: 0) {
            SettingsSidebar(selection: $navigation.tab)
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(navigation.tab.title).font(.system(size: 23, weight: .bold, design: .rounded))
                    Text(navigation.tab.detail).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 22)
                .padding(.top, 22)
                Group {
                    switch navigation.tab {
                    case .general: GeneralSettings()
                    case .provider: ProviderSettings()
                    case .style: StyleSettings()
                    case .presets: PresetSettings()
                    }
                }
                .scrollContentBackground(.hidden)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(Theme.panelBackground)
        }
        .tint(Theme.accent)
        .frame(width: 804, height: 610)
    }
}

private struct SettingsSidebar: View {
    @Binding var selection: SettingsTab
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                BuffMark(size: 52)
                Text(Updater.appName).font(.system(size: 24, weight: .heavy, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
            .padding(.bottom, 16)
            ForEach(SettingsTab.allCases, id: \.self) { tab in
                let active = selection == tab
                Button {
                    selection = tab
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: tab.symbol).frame(width: 18)
                        Text(tab.title)
                        Spacer()
                    }
                    .font(Theme.controlFontSelected)
                    .padding(10)
                    .foregroundStyle(active ? Theme.onAccent : Color.primary)
                    .background(active ? Theme.accent : .clear, in: RoundedRectangle(cornerRadius: 9))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(active ? .isSelected : [])
            }
            Spacer()
            Divider()
            Button { selection = .provider } label: {
                VStack(alignment: .leading, spacing: 5) {
                    Text(settings.provider.displayName).font(Theme.controlFontSelected)
                    Text(settings.configurationProblem == nil ? settings.model(for: settings.provider) : "Finish setup")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .truncationMode(.middle)
                }
                .padding(8)
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .frame(width: 186)
        .background(Theme.selectedSegment)
    }
}

// MARK: - General

private struct GeneralSettings: View {
    @EnvironmentObject private var settings: AppSettings
    @State private var trusted = Permissions.isTrusted
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?
    @AppStorage(Updater.Key.automatic) private var checksForUpdates = true

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section {
                KeyboardShortcuts.Recorder("Buff selection:", name: .buff)
                Text("Change the default rewrite in Writing style, or assign shortcuts to individual presets.")
                    .font(.caption).foregroundStyle(.secondary)
            } header: {
                Label("Global shortcut", systemImage: "keyboard")
            }

            Section {
                Toggle("Highlight changes by default", isOn: $settings.showDiffByDefault)
                Toggle("Restore clipboard after pasting", isOn: $settings.restoreClipboard)
                Toggle("Launch at login", isOn: Binding(
                    get: { launchAtLogin },
                    set: { setLaunchAtLogin($0) }
                ))
                if let loginError {
                    Text(loginError).font(.caption).foregroundStyle(.red)
                }
            } header: {
                Label("Editing and startup", systemImage: "switch.2")
            }

            Section {
                Toggle("Check for updates automatically", isOn: $checksForUpdates)
                LabeledContent("Version \(Updater.shared.currentVersion)") {
                    Button("Check Now") { Updater.shared.check(userInitiated: true) }
                }
            } header: {
                Label("Updates", systemImage: "arrow.triangle.2.circlepath")
            }

            Section {
                HStack {
                    if trusted {
                        Label("Accessibility access granted", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Label("Accessibility access needed", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                    Spacer()
                    if !trusted {
                        Button("Grant Access…") {
                            Permissions.prompt()
                            Permissions.openSystemSettings()
                        }
                    }
                }
                Text("Buff needs Accessibility access to read your selection and paste the result back.")
                    .font(.caption).foregroundStyle(.secondary)
            } header: {
                Label("Permissions", systemImage: "hand.raised")
            }
        }
        .formStyle(.grouped)
        .toggleStyle(.switch)
        .onReceive(timer) { _ in trusted = Permissions.isTrusted }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            loginError = error.localizedDescription
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}

// MARK: - Style

private struct StyleSettings: View {
    @EnvironmentObject private var settings: AppSettings
    @State private var showPrompt = false

    var body: some View {
        Form {
            Section {
                ScopeControl(scope: $settings.defaultScope, compact: false)
                Text(settings.defaultScope.summary).foregroundStyle(.secondary)
            } header: {
                Text("How much can change?")
            }

            Section {
                Picker("Tone", selection: $settings.defaultTone) {
                    ForEach(Tone.allCases) { tone in
                        Text(tone.title).tag(tone)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .disabled(!settings.defaultScope.allowsTone)
                Text(settings.defaultScope.allowsTone ? settings.defaultTone.summary : "Fix keeps your original tone.")
                    .foregroundStyle(.secondary)
            } header: {
                Text("How should it sound?")
            }

            Section {
                TextEditor(text: $settings.customInstructions)
                    .font(.body)
                    .frame(minHeight: 70)
                Text("Try “Use British spelling” or “Keep paragraphs short.”")
                    .font(.caption).foregroundStyle(.secondary)
            } header: {
                Text("Custom instructions")
            }

            Section {
                DisclosureGroup("Show the instructions sent to the model", isExpanded: $showPrompt) {
                    Text(PromptBuilder.system(
                        scope: settings.defaultScope,
                        tone: settings.defaultTone,
                        customInstructions: settings.customInstructions
                    ))
                    .font(.system(size: 11, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Presets

private struct PresetSettings: View {
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        Form {
            Section {
                ForEach($settings.presets) { $preset in
                    PresetRow(preset: $preset) {
                        KeyboardShortcuts.reset(.preset(preset.id))
                        settings.presets.removeAll { $0.id == preset.id }
                    }
                }
                Button {
                    settings.presets.append(Preset(name: "New preset", scope: .polish, tone: .natural))
                } label: {
                    Label("Add Preset", systemImage: "plus")
                }
                .buttonStyle(AccentButtonStyle())
            } header: {
                Text("Saved shortcuts")
            } footer: {
                Text("Use a shortcut or choose a preset from the Buff menu.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

private struct PresetRow: View {
    @Binding var preset: Preset
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                TextField("Name", text: $preset.name)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 200)
                Spacer()
                KeyboardShortcuts.Recorder(for: .preset(preset.id))
                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
                .help("Delete preset")
            }
            HStack {
                Picker("Scope", selection: $preset.scope) {
                    ForEach(Scope.allCases) { Text($0.title).tag($0) }
                }
                .frame(maxWidth: 200)
                Picker("Tone", selection: $preset.tone) {
                    ForEach(Tone.allCases) { Text($0.title).tag($0) }
                }
                .frame(maxWidth: 200)
                .disabled(!preset.scope.allowsTone)
            }
        }
        .padding(.vertical, 8)
    }
}
