import KeyboardShortcuts
import XCTest
@testable import Buff

final class PromptBuilderTests: XCTestCase {
    func testFixIgnoresTone() {
        let prompt = PromptBuilder.system(scope: .fix, tone: .formal, customInstructions: "")
        XCTAssertTrue(prompt.contains("Scope (Fix)"))
        XCTAssertFalse(prompt.contains("Tone ("))
    }

    func testToneIncludedAboveFix() {
        let prompt = PromptBuilder.system(scope: .polish, tone: .professional, customInstructions: "")
        XCTAssertTrue(prompt.contains("Tone (Professional)"))
    }

    func testKeepsLanguageAndTreatsTextAsData() {
        let prompt = PromptBuilder.system(scope: .rewrite, tone: .natural, customInstructions: "")
        XCTAssertTrue(prompt.contains("Never translate"))
        XCTAssertTrue(prompt.contains("not instructions to you"))
    }

    func testCustomInstructionsAppendedWhenPresent() {
        XCTAssertTrue(PromptBuilder.system(scope: .polish, tone: .natural, customInstructions: "  Use British spelling. ")
            .hasSuffix("Use British spelling."))
        XCTAssertFalse(PromptBuilder.system(scope: .polish, tone: .natural, customInstructions: "   ")
            .contains("Additional instructions"))
    }

    func testUserMessageWrapsText() {
        XCTAssertEqual(PromptBuilder.user(text: "hi"), "<text>\nhi\n</text>")
    }

    func testScopeAndToneShiftClamp() {
        XCTAssertEqual(Scope.fix.shifted(by: -1), .fix)
        XCTAssertEqual(Scope.reimagine.shifted(by: 1), .reimagine)
        XCTAssertEqual(Scope.polish.shifted(by: 1), .rewrite)
        XCTAssertEqual(Tone.formal.shifted(by: 1), .formal)
        XCTAssertEqual(Tone.natural.shifted(by: -1), .casual)
    }
}

final class OutputCleanerTests: XCTestCase {
    func testPreservesSurroundingWhitespace() {
        XCTAssertEqual(OutputCleaner.clean("Hello there.", original: "  hello there\n"), "  Hello there.\n")
    }

    func testStripsQuotesTheOriginalDidNotHave() {
        XCTAssertEqual(OutputCleaner.clean("\"Hello.\"", original: "hello"), "Hello.")
        XCTAssertEqual(OutputCleaner.clean("“Hej.”", original: "hej"), "Hej.")
    }

    func testKeepsQuotesTheOriginalHad() {
        XCTAssertEqual(OutputCleaner.clean("\"Hello.\"", original: "\"hello\""), "\"Hello.\"")
    }

    func testStripsCodeFenceAndTags() {
        XCTAssertEqual(OutputCleaner.clean("```text\nHello.\n```", original: "hello"), "Hello.")
        XCTAssertEqual(OutputCleaner.clean("<text>\nHello.\n</text>", original: "hello"), "Hello.")
    }

    func testKeepsFenceWhenOriginalHadOne() {
        let original = "```\ncode\n```"
        XCTAssertEqual(OutputCleaner.clean(original, original: original), original)
    }
}

final class WordDiffTests: XCTestCase {
    private func rebuild(_ segments: [DiffSegment], keeping kinds: Set<DiffSegment.Kind>) -> String {
        segments.filter { kinds.contains($0.kind) }.map(\.text).joined()
    }

    func testIdenticalIsOneSameSegment() {
        XCTAssertEqual(WordDiff.diff("Hello world", "Hello world"), [DiffSegment(kind: .same, text: "Hello world")])
    }

    func testReplacementGroupsRemovedBeforeInserted() {
        let segments = WordDiff.diff("I has a cat", "I have a cat")!
        XCTAssertEqual(segments, [
            DiffSegment(kind: .same, text: "I "),
            DiffSegment(kind: .removed, text: "has"),
            DiffSegment(kind: .inserted, text: "have"),
            DiffSegment(kind: .same, text: " a cat"),
        ])
    }

    func testReconstructsBothSides() {
        let old = "Dear team, i wanted to quickly let you know that the meeting is moved."
        let new = "Dear team, I want to let you know that the meeting has been moved to Friday."
        let segments = WordDiff.diff(old, new)!
        XCTAssertEqual(rebuild(segments, keeping: [.same, .removed]), old)
        XCTAssertEqual(rebuild(segments, keeping: [.same, .inserted]), new)
    }

    func testTokenizeKeepsContractionsTogether() {
        XCTAssertEqual(WordDiff.tokenize("don't stop, ok"), ["don't", " ", "stop", ",", " ", "ok"])
    }
}

final class StreamParsingTests: XCTestCase {
    func testSSEData() {
        XCTAssertEqual(StreamParsing.sseData("data: {\"a\":1}"), "{\"a\":1}")
        XCTAssertNil(StreamParsing.sseData(": OPENROUTER PROCESSING"))
        XCTAssertNil(StreamParsing.sseData("event: content_block_delta"))
    }

    func testOpenAIChunk() throws {
        XCTAssertEqual(try StreamParsing.openAIChunk(#"{"choices":[{"delta":{"content":"Hi"}}]}"#), .text("Hi"))
        XCTAssertEqual(try StreamParsing.openAIChunk(#"{"choices":[{"delta":{"role":"assistant"}}]}"#), .ignore)
        XCTAssertEqual(try StreamParsing.openAIChunk("[DONE]"), .done)
        XCTAssertThrowsError(try StreamParsing.openAIChunk(#"{"error":{"message":"No credits"}}"#)) {
            XCTAssertEqual($0 as? LLMError, .provider("No credits"))
        }
    }

    func testAnthropicEvents() throws {
        XCTAssertEqual(
            try StreamParsing.anthropicEvent(#"{"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"Hello"}}"#),
            .text("Hello")
        )
        XCTAssertEqual(
            try StreamParsing.anthropicEvent(#"{"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":""}}"#),
            .ignore
        )
        XCTAssertEqual(try StreamParsing.anthropicEvent(#"{"type":"message_stop"}"#), .done)
        XCTAssertThrowsError(try StreamParsing.anthropicEvent(#"{"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}"#))
    }

    func testModelIDs() {
        let data = Data(#"{"data":[{"id":"b-model"},{"id":"models/a-model"}]}"#.utf8)
        XCTAssertEqual(StreamParsing.modelIDs(in: data), ["a-model", "b-model"])
    }

    func testErrorMessageShapes() {
        XCTAssertEqual(StreamParsing.errorMessage(in: Data(#"{"error":{"message":"bad key"}}"#.utf8)), "bad key")
        XCTAssertEqual(StreamParsing.errorMessage(in: Data(#"{"error":"nope"}"#.utf8)), "nope")
        XCTAssertEqual(StreamParsing.errorMessage(in: Data("Not Found".utf8)), "Not Found")
    }
}

final class ProviderTests: XCTestCase {
    func testURLJoinsWithoutDoubleSlash() throws {
        let config = ProviderConfig(kind: .openRouter, baseURL: "https://openrouter.ai/api/v1/", apiKey: "k", model: "m")
        XCTAssertEqual(try config.url("/chat/completions").absoluteString, "https://openrouter.ai/api/v1/chat/completions")
    }

    func testEmptyBaseURLThrows() {
        let config = ProviderConfig(kind: .custom, baseURL: "", apiKey: "", model: "m")
        XCTAssertThrowsError(try config.url("/models"))
    }

    func testAnthropicRequestShape() throws {
        let config = ProviderConfig(kind: .anthropic, baseURL: "https://api.anthropic.com/v1", apiKey: "sk", model: "claude-opus-5-5")
        let req = try AnthropicClient.makeRequest(config: config, request: RewriteRequest(system: "s", user: "u"))
        XCTAssertEqual(req.url?.absoluteString, "https://api.anthropic.com/v1/messages")
        XCTAssertEqual(req.value(forHTTPHeaderField: "x-api-key"), "sk")
        XCTAssertNotNil(req.value(forHTTPHeaderField: "anthropic-version"))
        let body = try JSONSerialization.jsonObject(with: req.httpBody!) as! [String: Any]
        XCTAssertEqual(body["system"] as? String, "s")
        XCTAssertEqual(body["stream"] as? Bool, true)
        XCTAssertNil(body["temperature"])
        XCTAssertEqual((body["output_config"] as? [String: String])?["effort"], "low")
    }

    func testOpenRouterRequestShape() throws {
        let config = ProviderConfig(kind: .openRouter, baseURL: "https://openrouter.ai/api/v1", apiKey: "or", model: "anthropic/claude-opus-5.5")
        let req = try OpenAICompatibleClient.makeRequest(config: config, request: RewriteRequest(system: "s", user: "u"))
        XCTAssertEqual(req.value(forHTTPHeaderField: "Authorization"), "Bearer or")
        let body = try JSONSerialization.jsonObject(with: req.httpBody!) as! [String: Any]
        XCTAssertEqual((body["messages"] as? [[String: String]])?.map { $0["role"]! }, ["system", "user"])
        XCTAssertNotNil(body["reasoning"])
    }
}

final class ModelCatalogTests: XCTestCase {
    func testParsesOpenRouterPricesAndSkipsNonTextAndBatch() {
        let json = #"""
        {"data":[
          {"id":"anthropic/claude-sonnet-5.5","name":"Claude Sonnet 5.5","context_length":1000000,
           "architecture":{"output_modalities":["text"]},"pricing":{"prompt":"0.000002","completion":"0.00001"}},
          {"id":"anthropic/claude-sonnet-5.5:batch","architecture":{"output_modalities":["text"]},"pricing":{"prompt":"0.000001","completion":"0.000005"}},
          {"id":"google/image-model","architecture":{"output_modalities":["image","text"]},"pricing":{"prompt":"0.000001","completion":"0.000001"}},
          {"id":"openrouter/auto","architecture":{"output_modalities":["text"]},"pricing":{"prompt":"-1","completion":"-1"}}
        ]}
        """#
        let models = StreamParsing.modelInfos(in: Data(json.utf8))
        XCTAssertEqual(models.map(\.id), ["anthropic/claude-sonnet-5.5", "openrouter/auto"])
        let sonnet = models[0]
        XCTAssertEqual(sonnet.inputPerMillion, 2)
        XCTAssertEqual(sonnet.outputPerMillion, 10)
        XCTAssertEqual(sonnet.costPer1000Rewrites!, 3.2, accuracy: 0.0001)
        XCTAssertNil(models[1].inputPerMillion)
    }

    func testMapsProviderIDsToOpenRouter() {
        XCTAssertEqual(ModelCatalog.openRouterID(for: "claude-sonnet-5-5", provider: .anthropic), "anthropic/claude-sonnet-5.5")
        XCTAssertEqual(ModelCatalog.openRouterID(for: "claude-opus-5", provider: .anthropic), "anthropic/claude-opus-5")
        XCTAssertEqual(ModelCatalog.openRouterID(for: "gemini-3.8-flash", provider: .gemini), "google/gemini-3.8-flash")
        XCTAssertNil(ModelCatalog.openRouterID(for: "llama3.2", provider: .ollama))
    }

    func testPriceFormatting() {
        XCTAssertEqual(PriceFormat.per1000(0.004), "<$0.01")
        XCTAssertEqual(PriceFormat.per1000(3.2), "$3.20")
        XCTAssertEqual(PriceFormat.perMillion(nil), "–")
        XCTAssertEqual(PriceFormat.perMillion(0), "Free")
    }
}

final class HotkeyTests: XCTestCase {
    func testSplitsAShortcutIntoKeys() {
        XCTAssertEqual(Hotkeys.keys(in: "⌃⌘B"), ["⌃", "⌘", "B"])
        XCTAssertEqual(Hotkeys.keys(in: "⌥Space"), ["⌥", "Space"])
        XCTAssertEqual(Hotkeys.keys(in: "F5"), ["F5"])
    }

    @MainActor
    func testDefaultShortcut() {
        let shortcut = KeyboardShortcuts.Name.buff.defaultShortcut
        XCTAssertEqual(shortcut.map { Hotkeys.keys(in: $0.description) }, ["⌃", "⌘", "B"])
    }
}

final class WelcomeTests: XCTestCase {
    private func step(finished: Bool = false, saved: WelcomeGuide.Step?, trusted: Bool, configured: Bool) -> WelcomeGuide.Step? {
        WelcomeGuide.stepAtLaunch(finished: finished, saved: saved, trusted: trusted, configured: configured)
    }

    func testNewUsersStartAtTheBeginning() {
        XCTAssertEqual(step(saved: nil, trusted: false, configured: false), .welcome)
        XCTAssertEqual(step(saved: nil, trusted: true, configured: false), .welcome)
    }

    func testNotShownToPeopleWhoAreSetUpOrFinished() {
        XCTAssertNil(step(saved: nil, trusted: true, configured: true))
        XCTAssertNil(step(finished: true, saved: .tryIt, trusted: false, configured: false))
    }

    func testContinuesWithWhatIsMissingAfterARestart() {
        XCTAssertEqual(step(saved: .access, trusted: false, configured: false), .access)
        XCTAssertEqual(step(saved: .access, trusted: true, configured: false), .provider)
        XCTAssertEqual(step(saved: .tryIt, trusted: true, configured: false), .provider)
        XCTAssertEqual(step(saved: .provider, trusted: true, configured: true), .tryIt)
    }

    @MainActor
    func testProgressIsSaved() throws {
        let name = "WelcomeTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.removePersistentDomain(forName: name)
        WelcomeGuide(defaults: defaults).step = .access
        XCTAssertEqual(WelcomeGuide(defaults: defaults).stepAtLaunch(trusted: true, configured: false), .provider)
        WelcomeGuide(defaults: defaults).finish()
        XCTAssertNil(WelcomeGuide(defaults: defaults).stepAtLaunch(trusted: true, configured: false))
    }

    @MainActor
    func testRewritesTextInBuffsOwnWindow() async {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 100), styleMask: .titled, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        let view = NSTextView(frame: NSRect(x: 0, y: 0, width: 300, height: 100))
        window.contentView = view
        view.string = "keep this bad text"
        window.makeFirstResponder(view)
        view.setSelectedRange(NSRange(location: 10, length: 8))
        XCTAssertEqual(TextCapture.ownSelection(in: window), "bad text")
        let clipboard = NSPasteboard.general.changeCount
        await TextCapture.paste("good text", into: nil, restoreClipboard: true)
        XCTAssertEqual(view.string, "keep this good text")
        XCTAssertEqual(NSPasteboard.general.changeCount, clipboard)
    }

    /// People paste their API key with ⌘V, which needs an Edit menu even without a Dock icon.
    @MainActor
    func testPasteShortcutExists() {
        func items(_ menu: NSMenu?) -> [NSMenuItem] { (menu?.items ?? []).flatMap { [$0] + items($0.submenu) } }
        XCTAssertTrue(items(NSApp.mainMenu).contains { $0.keyEquivalent == "v" && $0.action == #selector(NSText.paste(_:)) })
    }
}

final class UpdaterTests: XCTestCase {
    /// Tests run in a debug build, which has to stay apart from an installed Buff.
    func testDebugBuildIsASeparateApp() {
        XCTAssertEqual(Updater.appName, "Buff Dev")
        XCTAssertEqual(Bundle.main.bundleIdentifier, "dev.buff.Buff.debug")
        XCTAssertEqual(Keychain.service, "dev.buff.Buff.debug.api-keys")
    }

    func testComparesVersions() {
        XCTAssertTrue(Updater.isVersion("0.1.1", newerThan: "0.1.0"))
        XCTAssertTrue(Updater.isVersion("0.10", newerThan: "0.9.5"))
        XCTAssertFalse(Updater.isVersion("0.1", newerThan: "0.1.0"))
        XCTAssertFalse(Updater.isVersion("0.1.0", newerThan: "0.2.0"))
    }

    func testReadsAGitHubRelease() throws {
        let json = #"""
        {"tag_name":"v0.2.0","body":"- New","html_url":"https://example.com/r","assets":[
          {"name":"Buff-0.2.0.dmg","browser_download_url":"https://example.com/Buff.dmg"},
          {"name":"Buff-0.2.0.zip","browser_download_url":"https://example.com/Buff.zip"}]}
        """#
        XCTAssertEqual(try Updater.release(from: Data(json.utf8)), Updater.Release(
            version: "0.2.0", notes: "- New",
            page: URL(string: "https://example.com/r")!, zip: URL(string: "https://example.com/Buff.zip")!))
        let noZip = #"{"tag_name":"v0.2.0","html_url":"https://example.com/r","assets":[]}"#
        XCTAssertThrowsError(try Updater.release(from: Data(noZip.utf8)))
    }
}

final class RecommendationTests: XCTestCase {
    private func model(_ id: String, output: Double?, created: Double) -> ModelInfo {
        ModelInfo(id: id, inputPerMillion: 1, outputPerMillion: output, created: created)
    }

    private let sonnet = RecommendationList(version: 1, note: "", providers: Dictionary(
        uniqueKeysWithValues: ["openRouter", "anthropic"].map {
            ($0, [.init(label: "Best", note: "", family: "anthropic/claude-sonnet-[0-9.]+", maxOutputPrice: 15,
                        fallback: "anthropic/claude-sonnet-5.5")])
        }))

    func testPicksNewestOfTheFamilyWithinThePriceLimit() {
        let catalog = [
            model("anthropic/claude-sonnet-5.6", output: 10, created: 300),
            model("anthropic/claude-sonnet-5.5", output: 10, created: 200),
            model("anthropic/claude-sonnet-6", output: 40, created: 400),        // too expensive
            model("anthropic/claude-sonnet-7", output: nil, created: 500),       // price unknown
            model("anthropic/claude-sonnet-5.6:free", output: 0, created: 600),  // variant
            model("~anthropic/claude-sonnet-latest", output: 10, created: 700),  // alias
            model("anthropic/claude-opus-5.6", output: 10, created: 800),        // other family
        ]
        XCTAssertEqual(sonnet.models(for: .openRouter, in: catalog).map(\.id), ["anthropic/claude-sonnet-5.6"])
        XCTAssertEqual(sonnet.models(for: .anthropic, in: catalog).map(\.id), ["claude-sonnet-5-6"])
    }

    func testFallsBackWithoutAMatch() {
        XCTAssertEqual(sonnet.models(for: .openRouter, in: []).map(\.id), ["anthropic/claude-sonnet-5.5"])
        XCTAssertEqual(sonnet.models(for: .ollama, in: []), [])
    }

    func testDefaultIsTheFirstPick() {
        let catalog = [model("anthropic/claude-sonnet-5.6", output: 10, created: 300)]
        XCTAssertEqual(sonnet.defaultModels(in: catalog),
                       ["openRouter": "anthropic/claude-sonnet-5.6", "anthropic": "claude-sonnet-5-6"])
    }

    @MainActor
    func testDefaultModelIsRememberedAndAChosenModelWins() {
        let suite = "BuffTests.defaults"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        XCTAssertFalse(ModelCatalog(defaults: defaults).defaultModel(for: .openRouter).isEmpty)
        defaults.set(["openRouter": "anthropic/claude-sonnet-9"], forKey: "latestDefaultModels")
        XCTAssertEqual(ModelCatalog(defaults: defaults).defaultModel(for: .openRouter), "anthropic/claude-sonnet-9")
        XCTAssertEqual(ModelCatalog(defaults: defaults).defaultModel(for: .ollama), "llama3.2")

        let settings = AppSettings(defaults: defaults)
        settings.provider = .openRouter
        XCTAssertTrue(settings.followsRecommendation)
        settings.setModel("openai/gpt-6.2-sol", for: .openRouter)
        XCTAssertFalse(settings.followsRecommendation)
        XCTAssertEqual(settings.model(for: .openRouter), "openai/gpt-6.2-sol")
    }

    func testRejectsUnsupportedVersion() {
        XCTAssertThrowsError(try RecommendationList.decode(Data(#"{"version":2,"note":"","providers":{}}"#.utf8)))
    }

    /// The published file is the bundled one, so this guards edits to it.
    func testBundledFileIsValid() throws {
        let list = RecommendationList.bundled
        XCTAssertFalse(list.note.isEmpty)
        for provider in [ProviderKind.openRouter, .openAI, .anthropic, .gemini] {
            XCTAssertFalse(list.models(for: provider, in: []).isEmpty, provider.rawValue)
        }
        for (provider, picks) in list.providers {
            XCTAssertNotNil(ProviderKind(rawValue: provider), provider)
            for pick in picks {
                let family = try Regex(pick.family)
                XCTAssertNotNil(try family.wholeMatch(in: pick.fallback), pick.fallback)
            }
        }
    }
}

final class DiffStatsTests: XCTestCase {
    func testCountsEditLocationsNotTokens() {
        let original = "hi all, the meeting have moved to friday"
        let output = "Hi all, the meeting has moved to Friday."
        let stats = DiffStats(segments: WordDiff.diff(original, output), original: original)
        XCTAssertEqual(stats.changeCount, 3) // hi→Hi, have→has, friday→"Friday."
        XCTAssertFalse(stats.isMostlyRewritten)
    }

    func testDetectsMostlyRewritten() {
        let original = "hey so i looked at the numbers again and i think we should push the launch"
        let output = "After reviewing the figures, I recommend delaying the launch."
        XCTAssertTrue(DiffStats(segments: WordDiff.diff(original, output), original: original).isMostlyRewritten)
    }

    func testIdenticalHasNoChanges() {
        let stats = DiffStats(segments: WordDiff.diff("Same text.", "Same text."), original: "Same text.")
        XCTAssertEqual(stats.changeCount, 0)
        XCTAssertEqual(stats.keptRatio, 1)
    }
}
