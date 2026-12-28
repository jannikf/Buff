import SwiftUI

struct ProviderSettings: View {
    @EnvironmentObject private var settings: AppSettings
    @ObservedObject private var catalog = ModelCatalog.shared
    @State private var apiKey = ""
    @State private var browsing = false
    @State private var testState: TestState = .idle

    enum TestState: Equatable {
        case idle, running, success(String), failure(String)
    }

    private var provider: ProviderKind { settings.provider }
    private var isLocal: Bool { provider == .ollama || provider == .lmStudio }

    var body: some View {
        Form {
            connectionSection
            modelSection
            testSection
            if !Recommendations.models(for: provider).isEmpty { recommendedSection }
        }
        .formStyle(.grouped)
        .onAppear { apiKey = settings.apiKey(for: provider) }
        .task { await catalog.refreshIfNeeded() }
        .onChange(of: settings.provider) { _, new in
            apiKey = settings.apiKey(for: new)
            testState = .idle
        }
        .sheet(isPresented: $browsing) {
            ModelBrowser(provider: provider) { settings.setModel($0, for: provider) }
                .environmentObject(settings)
        }
    }

    // MARK: Sections

    private var connectionSection: some View {
        Section {
            Picker("Provider", selection: $settings.provider) {
                ForEach(ProviderKind.allCases) { Text($0.displayName).tag($0) }
            }

            if provider.showsKeyField {
                SecureField(provider.requiresKey ? "API key" : "API key (optional)", text: $apiKey)
                    .onChange(of: apiKey) { _, new in settings.setAPIKey(new, for: provider) }
                if let url = provider.keyPageURL {
                    Link("Get a \(provider.displayName) API key", destination: url).font(.caption)
                }
            }

            TextField("Base URL", text: Binding(
                get: { settings.baseURLOverride(for: provider) },
                set: { settings.setBaseURL($0, for: provider) }
            ), prompt: Text(provider.defaultBaseURL.isEmpty ? "https://example.com/v1" : provider.defaultBaseURL))
        } header: {
            Label("Connection", systemImage: "network")
        } footer: {
            Text("Keys are stored in your macOS Keychain.").font(.caption).foregroundStyle(.secondary)
        }
    }

    private var modelSection: some View {
        Section {
            HStack {
                TextField("Model", text: Binding(
                    get: { settings.model(for: provider) },
                    set: { settings.setModel($0, for: provider) }
                ), prompt: Text(provider.defaultModel.isEmpty ? "model-id" : provider.defaultModel))
                Button("Browse…") { browsing = true }
            }
            Text(priceLine(for: settings.model(for: provider)))
                .font(.caption)
                .foregroundStyle(.secondary)
        } header: {
            Label("Model", systemImage: "cpu")
        }
    }

    private var recommendedSection: some View {
        Section {
            ForEach(Recommendations.models(for: provider)) { pick in
                RecommendedRow(
                    pick: pick,
                    info: catalog.info(for: pick.id, provider: provider),
                    isCurrent: settings.model(for: provider) == pick.id
                ) {
                    settings.setModel(pick.id, for: provider)
                }
            }
        } header: {
            Label("Recommended for rewriting", systemImage: "star")
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                Text(Recommendations.overkillNote)
                Text("Estimates assume ~\(Int(ModelInfo.typicalInputTokens)) tokens in and "
                     + "~\(Int(ModelInfo.typicalOutputTokens)) out per rewrite, using OpenRouter list prices. "
                     + "Thinking models also bill reasoning tokens.")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    private var testSection: some View {
        Section {
            HStack {
                Button("Test Connection") { Task { await test() } }
                    .buttonStyle(AccentButtonStyle())
                    .disabled(testState == .running)
                if testState == .running { ProgressView().controlSize(.small) }
                Spacer()
            }
            switch testState {
            case .success(let text):
                Label(text, systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    .textSelection(.enabled)
            case .failure(let text):
                Label(text, systemImage: "xmark.octagon.fill").foregroundStyle(.red)
                    .textSelection(.enabled)
            default:
                EmptyView()
            }
        }
    }

    // MARK: Helpers

    private func priceLine(for model: String) -> String {
        if isLocal { return "Runs on your Mac. Free." }
        if let info = catalog.info(for: model, provider: provider) { return PriceFormat.summary(info) }
        if catalog.isLoading { return "Loading prices…" }
        return "No price found for this model."
    }

    private func test() async {
        testState = .running
        let sample = "i has went to the store yesterday and buyed three apple"
        let request = PromptBuilder.request(text: sample, scope: .fix, tone: .natural, customInstructions: "")
        let started = Date()
        do {
            var reply = ""
            for try await delta in settings.makeClient().stream(request) { reply += delta }
            let cleaned = OutputCleaner.clean(reply, original: sample)
            guard !cleaned.isEmpty else { throw LLMError.emptyResponse }
            let seconds = String(format: "%.1f", Date().timeIntervalSince(started))
            testState = .success("“\(cleaned)” (\(seconds)s)")
        } catch {
            testState = .failure(error.localizedDescription)
        }
    }
}

private struct RecommendedRow: View {
    let pick: RecommendedModel
    let info: ModelInfo?
    let isCurrent: Bool
    let onUse: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(info?.name ?? pick.id).fontWeight(.medium)
                    Text(pick.label)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Theme.accent.opacity(0.15)))
                        .foregroundStyle(Theme.accent)
                }
                Text(pick.note).font(.caption).foregroundStyle(.secondary)
                if let info, info.inputPerMillion != nil {
                    Text("\(PriceFormat.perMillion(info.inputPerMillion)) in · "
                         + "\(PriceFormat.perMillion(info.outputPerMillion)) out per M tokens · "
                         + "≈ \(PriceFormat.per1000(info.costPer1000Rewrites)) per 1,000 rewrites")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            Spacer()
            if isCurrent {
                Label("In use", systemImage: "checkmark")
                    .font(.caption)
                    .foregroundStyle(.green)
            } else {
                Button("Use", action: onUse)
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Browser

/// Every model the provider offers, with prices where known, sortable by price.
private struct ModelBrowser: View {
    let provider: ProviderKind
    let onPick: (String) -> Void

    @EnvironmentObject private var settings: AppSettings
    @ObservedObject private var catalog = ModelCatalog.shared
    @Environment(\.dismiss) private var dismiss

    @State private var rows: [ModelInfo] = []
    @State private var loading = true
    @State private var error: String?
    @State private var query = ""
    @State private var selection: ModelInfo.ID?
    @State private var sortOrder = [KeyPathComparator(\ModelInfo.sortCost)]

    private var filtered: [ModelInfo] {
        let matches = query.isEmpty ? rows : rows.filter {
            $0.id.localizedCaseInsensitiveContains(query) || ($0.name ?? "").localizedCaseInsensitiveContains(query)
        }
        return matches.sorted(using: sortOrder)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(provider.displayName).font(.headline)
                Spacer()
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.accent)
                TextField("Search \(rows.count) models", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 260)
                if loading { ProgressView().controlSize(.small) }
            }
            .padding(12)

            if let error {
                Text(error).foregroundStyle(.red).padding()
                Spacer()
            } else {
                Table(filtered, selection: $selection, sortOrder: $sortOrder) {
                    TableColumn("Model", value: \.id) { model in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(model.name ?? model.id)
                            if model.name != nil {
                                Text(model.id).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    TableColumn("In / M", value: \.sortInput) { Text(PriceFormat.perMillion($0.inputPerMillion)) }
                        .width(70)
                    TableColumn("Out / M", value: \.sortOutput) { Text(PriceFormat.perMillion($0.outputPerMillion)) }
                        .width(70)
                    TableColumn("≈ 1,000 rewrites", value: \.sortCost) {
                        Text(PriceFormat.per1000($0.costPer1000Rewrites))
                    }
                    .width(110)
                }
                .onChange(of: query) { selection = nil }
                .contextMenu(forSelectionType: ModelInfo.ID.self) { _ in
                } primaryAction: { ids in
                    if let id = ids.first { pick(id) }
                }
            }

            HStack {
                Text("Double-click a model to use it.").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Use Model") { if let selection { pick(selection) } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(selection == nil)
            }
            .padding(12)
        }
        .background(Theme.panelBackground)
        .tint(Theme.accent)
        .frame(width: 680, height: 520)
        .task { await load() }
    }

    private func pick(_ id: String) {
        onPick(id)
        dismiss()
    }

    private func load() async {
        loading = true
        defer { loading = false }
        await catalog.refreshIfNeeded()
        if provider == .openRouter, !catalog.models.isEmpty {
            rows = catalog.models
            return
        }
        do {
            let ids = try await settings.makeClient(for: provider).listModels()
            rows = ids.map { catalog.info(for: $0, provider: provider) ?? ModelInfo(id: $0) }
            if rows.isEmpty { error = "The provider returned no models." }
        } catch {
            self.error = error.localizedDescription
        }
    }
}

private extension ModelInfo {
    // Unknown prices sort last.
    var sortInput: Double { inputPerMillion ?? .greatestFiniteMagnitude }
    var sortOutput: Double { outputPerMillion ?? .greatestFiniteMagnitude }
    var sortCost: Double { costPer1000Rewrites ?? .greatestFiniteMagnitude }
}
