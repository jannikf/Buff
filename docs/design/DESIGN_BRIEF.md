# Buff — Design Brief

*Working name; it will change. Design for a name of 5–8 letters, and keep the brand easy to swap.*

## 1. What it is

Buff is a small macOS menu bar utility. You select text in any app, press a hotkey, and an AI rewrite of that text appears in a floating panel next to your cursor. Press **Enter** and the rewrite replaces your selection. Press **Esc** and nothing happens.

The whole round trip should take a few seconds and feel like Spotlight: summoned, used, gone. Most people will use it dozens of times a day, in email, Slack, docs and forms, often in Danish and English.

**Design principles**

1. **Keyboard-first.** Every action has a key. The mouse is optional.
2. **Fast and calm.** The panel appears instantly, text streams in, and nothing flashes or jumps around.
3. **Trust through visibility.** You always see what will be pasted, can compare it with your original, and can see exactly what changed.
4. **Native macOS.** It should feel like it belongs next to Spotlight, Raycast and the system menu bar. It supports light and dark mode, vibrancy where it helps, and SF Pro / SF Symbols.
5. **Invisible when idle.** No Dock icon and no main window. Only a menu bar icon.

**Platform:** macOS 14+, built in SwiftUI with an AppKit floating panel. All visual tokens live in one `Theme.swift` file, so the design can change without touching logic.

## 2. The core flow

1. The user selects text in any app.
2. They press **Hyper + A** (⌃⌥⇧⌘A; rebindable). Presets can have shortcuts of their own.
3. The **Rewrite panel** appears near the mouse cursor and immediately starts streaming the rewrite.
4. Optionally, the user adjusts **Scope** or **Tone**. Each change re-runs the rewrite, and previous results are cached, so switching back is instant.
5. **Enter** pastes the rewrite over the original selection; the panel closes and focus returns to the original app.
   **Esc** or a click outside cancels. **⌘C** copies the rewrite instead of pasting.

## 3. Key concept: Scope × Tone

The rewrite is controlled by two independent settings. They are the heart of the product, so make them feel tactile and obvious.

**Scope: how much the AI may change** (an ordered scale, low → high)

| # | Name | Meaning |
|---|---|---|
| 1 | **Fix** | Spelling, grammar and punctuation only. Your words stay. |
| 2 | **Polish** | Also smooths awkward phrasing and word choice. Same structure. |
| 3 | **Rewrite** | Restructures sentences for clarity and flow. Same meaning. |
| 4 | **Reimagine** | Free rewrite. May tighten and reorganise substantially. |

**Tone: how it should sound** (an ordered scale, casual → formal)

| Name | Meaning |
|---|---|
| **Casual** | Relaxed and friendly. |
| **Natural** | Keeps your current tone (the neutral, default position). |
| **Professional** | Clear and confident, for work. |
| **Formal** | Polished, for official correspondence. |

- **Tone does not apply at Fix**, which only corrects errors, so the tone control is disabled at that scope. Make that state clear without being noisy.
- Both are ordered scales, so sliders, steppers or a 2D grid are all valid ideas, not just segmented controls.
- Keyboard: **← / →** (or **1–4**) changes scope; **↑ / ↓** changes tone (↑ = more formal).
- The **default** Scope and Tone are set in Settings. **Presets** are named combinations (e.g. "Quick fix" = Fix, "Work message" = Polish + Professional).

## 4. Surfaces to design

### 4.1 Menu bar icon and menu

- **Icon:** a monochrome template icon. Today it's the SF Symbol `dumbbell.fill` as a placeholder. We'd love a simple flexed bicep (see 4.5) that still reads at 16 pt. Consider a subtle "working" state while a rewrite runs, such as the arm flexing.
- **Menu items:**
  - Buff Selection (shows the global shortcut)
  - Presets ▸ (each preset, with its shortcut if it has one)
  - Grant Accessibility Access… (only when the permission is missing)
  - Settings… ⌘,
  - Quit Buff ⌘Q

### 4.2 The Rewrite panel (the main design challenge)

A floating, non-activating panel (like Spotlight) placed just below the mouse cursor and kept within the screen.

- **Size:** default 580 × 380 pt, minimum 420 × 240, resizable. It floats above other windows and appears on every Space, including over full-screen apps.
- **Chrome:** no title bar buttons. Esc and a click outside close it. You can drag it by its background.
- **Focus:** it takes keyboard focus without activating the app, so the app underneath keeps its selection.

**Content, top to bottom (current layout; feel free to rethink it):**

1. **Scope control** (4 steps) and **Tone control** (4 steps).
2. **Result area** shows the rewritten text, scrollable and selectable. Body text is about 14 pt. Text can be anything from one line to several paragraphs.
3. **"Original" disclosure** shows the text the user selected, collapsed by default.
4. **Footer:**
   - Left: the active preset name (if any) and the model name, e.g. "Work message · claude-sonnet-5.5".
   - Right: key hints: **⌘D** Show changes · **⌘R** Retry · **⌘C** Copy · **esc** Cancel · **↩** Paste. Paste is dimmed until a result is ready.

**States the panel must handle:**

| State | What shows |
|---|---|
| **Starting** | The rewrite request has been sent but no text has arrived yet. A spinner and "Rewriting…" today. Design a nicer waiting state, perhaps a skeleton or a shimmer. |
| **Streaming** | Text appears word by word. A small activity indicator. Paste is disabled. |
| **Done** | The full result. Paste is enabled. |
| **Show changes (⌘D)** | A word-level diff: removed words in red strikethrough, inserted words highlighted green. It needs to stay readable in both light and dark mode, and when there are many changes. |
| **Error** | Examples: "Your account may be out of credits (HTTP 402)", "Check your API key", a network failure. Shows a message plus **Try Again** and **Open Settings…** buttons. |
| **No selection** | "No text selected. Select some text and press the shortcut again." plus Open Settings…. |
| **Not configured** | "Add your OpenRouter API key in Settings." plus Open Settings…. |
| **Tone disabled** | When Scope = Fix, the tone control is visibly inactive. |
| **Long text** | The result scrolls. The original stays collapsible. |

Keyboard shortcuts in the panel: **↩** paste · **esc** cancel · **← →** or **1–4** scope · **↑ ↓** tone · **⌘R** regenerate · **⌘D** toggle diff · **⌘C** copy and close · **⌘,** settings.

### 4.3 Settings window (4 tabs)

A standard macOS settings window, about 640 × 640 pt. It is currently a grouped `Form`.

**General**
- **Shortcut:** the global hotkey recorder ("Buff selection"), with a note that presets can have shortcuts of their own.
- **Behaviour:**
  - Highlight changes by default (toggle)
  - Restore clipboard after pasting (toggle, on by default)
  - Launch at login (toggle)
- **Permissions:** Accessibility status, either ✅ granted or ⚠️ needed with a **Grant Access…** button. Explains why: reading the selection and pasting the result back. The status updates live.

**Provider**
- **Connection:**
  - Provider picker: OpenRouter (default), OpenAI, Anthropic, Google Gemini, Ollama (local), LM Studio (local), Custom (OpenAI-compatible).
  - API key: a secure field, hidden for local providers, with a "Get a … API key" link.
  - Base URL: optional override, with the default shown as a placeholder.
  - Note: "Keys are stored in your macOS Keychain."
- **Model:**
  - A text field with the model id and a **Browse…** button.
  - A price line, e.g. "$2.00 in · $10.00 out per M tokens · ≈ $3.20 per 1,000 rewrites". Local models show "Runs on your Mac. Free."
- **Recommended for rewriting:** curated cards. Each has the model name, a badge (Best overall / Fastest & cheapest / Fast alternative / OpenAI alternative / Budget), a one-line note, a price line, and either **Use** or an "In use ✓" mark. Below them, a note explaining why top-tier models are overkill and what the estimate assumes.
- **Test Connection:** runs a sample Fix and shows the result and the time taken (success in green, failure in red).

**Model browser (sheet from Browse…)**
- A search field ("Search 300 models").
- A sortable table with columns Model (name plus id), In / M, Out / M, and ≈ per 1,000 rewrites. Unknown prices sort last.
- Double-click or **Use Model** to choose a model; **Cancel** closes the sheet.

**Style**
- **Default scope:** radio list with the descriptions from §3.
- **Default tone:** radio list. Disabled when the default scope is Fix.
- **Custom instructions:** free text, e.g. "Use British spelling", "Never use em dashes".
- **Show the instructions sent to the model:** a disclosure with the full prompt in monospace, for power users.

**Presets**
- A list of presets. Each has an editable name, Scope, Tone, a shortcut recorder and delete.
- **Add Preset**.
- Presets also appear in the menu bar menu.

### 4.4 First run and onboarding (not designed yet; please propose)

Today the Settings window simply opens on first launch. A short onboarding would help:
1. Welcome: what Buff does, in one sentence and one illustration.
2. Grant Accessibility (it deep-links to System Settings, and Buff detects when the user has granted it).
3. Choose a provider and paste an API key, with Test Connection.
4. Try it: a sample text field where the user presses the hotkey for the first time.

### 4.5 App icon

Needed for the Settings window, onboarding and Finder. There is no icon today.

**Brand idea:** the name is a pun. Buff polishes your text to a shine, and Buff also means muscular. The logo should lean into this with a flexed bicep 💪, maybe holding a pen, or a strong arm buffing a word to a sparkle. It should feel playful and a little cheeky, not like a gym app. The voice can join in lightly: the panel already says "Buffing…" while it works.

## 5. Constraints and notes for the designer

- **Accessibility:** full keyboard navigation, VoiceOver labels, and the diff must not rely on colour alone (strikethrough plus highlight, not just red and green).
- **Text:** the rewritten text is the hero. Readable size and generous line height; it must work for Danish characters (æ ø å) and long words.
- **Motion:** subtle at most: panel fade or scale in, text streaming, and an optional crossfade when switching Scope or Tone. Nothing that delays the first keystroke.
- **Light and dark mode** are both required.
- **Size and placement:** the panel appears near the cursor, so it should look good at its compact default size and stay usable at the 420 × 240 minimum.
- **Branding:** keep the name and logo easy to swap, since the name is temporary.

## 6. Ideas we'd welcome (optional)

- A more expressive Scope × Tone control, e.g. a small 4 × 4 grid, two sliders, or a dial.
- Showing the cost or model subtly in the panel without adding clutter.
- A better way to compare the original and the rewrite: side by side, inline diff, or flipping between them.
- A compact mode for one-line rewrites (e.g. a chat message) and an expanded mode for long text.

## 7. Current UI (for reference only)

Screenshots are in `current-ui/`: `panel.png`, `settings-general.png`, `settings-provider.png`, `settings-style.png`, `settings-presets.png`. They are standard system controls with no visual design yet. Known issue: the two segmented controls are too wide for the default panel width and touch its edges.
