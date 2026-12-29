# Developing Buff

## Build & run

Requires Xcode 26 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
make run       # generate project, build, launch from build/
make install   # copy to ~/Applications and launch (keeps the Accessibility grant on one stable copy)
make test      # unit tests
```

These build **Buff Dev**, a separate app with its own settings, API keys and Accessibility access, so it can run next to an installed Buff. It doesn't update itself. If both use the same shortcut, change one of them in Settings.

On first launch, the welcome guide (`UI/Welcome/`) asks for Accessibility access and an API key, and lets you try a rewrite. Open it at a step with `--args --welcome <0–3>`, and add `--dark` for dark mode.

Providers: OpenRouter, OpenAI, Anthropic, Google Gemini, Ollama, LM Studio and any OpenAI-compatible endpoint. Text to rewrite is treated as content, never as instructions. Results are cached per scope and tone while the panel is open.

## Recommended models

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

The installer window's background is drawn by `scripts/make-dmg-background.swift`. Its size and icon positions are in `packaging/DS_Store`, made by `scripts/make-dmg-layout.py`. Releases use both files as they are.
