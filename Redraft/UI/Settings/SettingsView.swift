import Combine
import KeyboardShortcuts
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var navigation: SettingsNavigation

    var body: some View {
        TabView(selection: $navigation.tab) {
            GeneralSettings()
                .tabItem { Label("General", systemImage: "gearshape") }
                .tag(SettingsTab.general)
            ProviderSettings()
                .tabItem { Label("Provider", systemImage: "network") }
                .tag(SettingsTab.provider)
            StyleSettings()
                .tabItem { Label("Style", systemImage: "textformat") }
                .tag(SettingsTab.style)
            PresetSettings()
                .tabItem { Label("Presets", systemImage: "list.bullet.rectangle") }
                .tag(SettingsTab.presets)
        }
        .frame(width: 640, height: 640)
    }
}

// MARK: - General

private struct GeneralSettings: View {
    @EnvironmentObject private var settings: AppSettings
    @State private var trusted = Permissions.isTrusted
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section {
                KeyboardShortcuts.Recorder("Redraft selection:", name: .redraft)
                Text("Uses your default style from the Style tab. Presets can have shortcuts of their own.")
                    .font(.caption).foregroundStyle(.secondary)
            } header: {
                Text("Shortcut")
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
                Text("Behaviour")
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
                Text("Redraft needs Accessibility access to read your selection and paste the result back.")
                    .font(.caption).foregroundStyle(.secondary)
            } header: {
                Text("Permissions")
            }
        }
        .formStyle(.grouped)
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
                Picker("Scope", selection: $settings.defaultScope) {
                    ForEach(Scope.allCases) { scope in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(scope.title)
                            Text(scope.summary).font(.caption).foregroundStyle(.secondary)
                        }
                        .tag(scope)
                    }
                }
                .pickerStyle(.radioGroup)
            } header: {
                Text("Default scope: how much may change")
            }

            Section {
                Picker("Tone", selection: $settings.defaultTone) {
                    ForEach(Tone.allCases) { tone in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(tone.title)
                            Text(tone.summary).font(.caption).foregroundStyle(.secondary)
                        }
                        .tag(tone)
                    }
                }
                .pickerStyle(.radioGroup)
                .disabled(!settings.defaultScope.allowsTone)
            } header: {
                Text("Default tone: how it should sound")
            } footer: {
                if !settings.defaultScope.allowsTone {
                    Text("Tone doesn't apply to Fix, which only corrects errors.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            Section {
                TextEditor(text: $settings.customInstructions)
                    .font(.body)
                    .frame(minHeight: 70)
                Text("For example: “Use British spelling.” or “Never use em dashes.”")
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
            } header: {
                Text("Presets")
            } footer: {
                Text("Each preset can have its own global shortcut. Presets also appear in the menu bar menu.")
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
        .padding(.vertical, 4)
    }
}
