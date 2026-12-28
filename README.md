# Buff (working name)

Select text anywhere on macOS, press **Hyper + A** (⌃⌥⇧⌘A), review the AI rewrite in a floating panel, press **↩** to paste it back.

## Build & run

Requires Xcode 27+ and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
make run       # generate project, build, launch from build/
make install   # copy to ~/Applications and launch (keeps the Accessibility grant on one stable copy)
make test      # unit tests
```

On first launch, grant **Accessibility** access (System Settings → Privacy & Security → Accessibility). Then add your API key under Settings → Provider.

## Panel shortcuts

| Key | Action |
|---|---|
| ↩ | Paste the rewrite into the original app |
| esc | Cancel |
| ← / → or 1–4 | Scope: Fix · Polish · Rewrite · Reimagine |
| ↑ / ↓ | Tone: Casual · Natural · Professional · Formal |
| ⌘R | Regenerate |
| ⌘D | Highlight changes (word diff) |
| ⌘C | Copy instead of pasting |
| ⌘, | Settings |

Results are cached per Scope × Tone combination while the panel is open, so flipping back is instant.

## Scope × Tone

- **Scope** = how much may change. *Fix* (errors only) → *Polish* (phrasing, same structure) → *Rewrite* (restructure, same meaning) → *Reimagine* (free, tighter).
- **Tone** = register. Ignored at *Fix*. *Natural* keeps the writer's tone.
- Always answers in the input's language; text is treated as content, never as instructions.
- **Presets** bundle a Scope × Tone with an optional global shortcut of their own.
- **Custom instructions** are appended to every request. The Style tab shows the exact prompt.

## Providers

OpenRouter (default), OpenAI, Anthropic, Google Gemini, Ollama, LM Studio, or any OpenAI-compatible endpoint. Keys are stored in the Keychain. "Browse…" lists the provider's models; "Test Connection" runs a sample Fix.

### Recommended models

The picks in Settings come from `Buff/Resources/recommendations.json`. Each names a model family, and Buff shows the newest one on OpenRouter within the price limit. People who haven't chosen a model get the first pick.

Installed copies read the file from `main`, so editing it there changes the picks without a release. The tests check that it's valid.

## Layout

```
Buff/
  App/          entry point, menu bar, hotkeys, BuffController (capture → panel → paste)
  Models/       Scope, Tone, Preset, ProviderKind
  Settings/     AppSettings (UserDefaults), Keychain
  Providers/    LLMClient protocol, OpenAI-compatible + Anthropic streaming clients, SSE parsing
  Prompting/    PromptBuilder, OutputCleaner, WordDiff
  TextCapture/  selection reading (Accessibility, ⌘C fallback), paste-back, clipboard snapshot
  UI/           Theme tokens, Panel (RewriteView), Settings
BuffTests/   prompt, cleaner, diff, parsing and request-shape tests
```

All visual decisions live in `UI/` (`Theme.swift` holds the tokens), so a redesign doesn't touch logic.

## How text capture works

1. Read `AXSelectedText` from the focused element (no clipboard involvement).
2. If that's empty (common in browsers and Electron apps), wait for the hotkey modifiers to be released, send ⌘C, read the clipboard, then restore the previous clipboard contents.
3. On paste: put the result on the clipboard (marked transient so clipboard managers skip it), reactivate the source app, send ⌘V, restore the clipboard after ~0.6 s.

Not sandboxed (Accessibility and synthetic key events aren't allowed in the App Store sandbox), so it's distributed directly. Local builds are signed with the Apple Development identity, releases with Developer ID and notarized.

## Releases

Installed copies check for a new release once a day (`App/Updater.swift`) and only install one that is signed by the same team and notarized.

Write `docs/release-notes/<version>.md`, push it to `main`, then **Actions → Release → Run workflow** with that version. The workflow tests Buff, signs it with a Developer ID, notarizes it with Apple and publishes a DMG and a zip as a GitHub Release. The secrets it needs are listed at the top of `.github/workflows/release.yml`.

`scripts/release.sh <version>` makes the same files locally (`SKIP_NOTARIZE=1` to try it without Apple).
