<p align="center">
  <img src="docs/images/icon.png" width="128" alt="Buff’s icon: a pencil flexing its muscles">
</p>

<h1 align="center">Buff</h1>

<p align="center">
  <b>Your words, in better shape.</b><br>
  Select text in any Mac app, press a shortcut and get a better version to paste right back.
</p>

<p align="center">
  <a href="https://github.com/jannikf/Buff/releases/latest"><img src="https://img.shields.io/github/v/release/jannikf/Buff?label=download&color=2447e5" alt="Download the latest version"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-555" alt="macOS 14 or later">
  <img src="https://img.shields.io/badge/notarized%20by-Apple-2ea44f" alt="Notarized by Apple">
</p>

<p align="center">
  <img src="docs/images/hero.png" width="820" alt="A hastily typed message, and the polished version in Buff’s panel">
</p>

## Why Buff

- **It works where you write.** Mail, Slack, Notes, your browser. There’s no copying back and forth to a chat window.
- **You decide how much changes.** Just fix the typos, or let Buff rewrite the whole thing.
- **It still sounds like you.** Keep your own tone, or make it more casual, professional or formal.
- **It keeps your language.** Write in Danish and you get Danish back.
- **Nothing changes until you say so.** You see the new text first, then paste it or close the panel.

## How it works

1. **Select** some text.
2. **Press** ⌃⌘B. You can pick another shortcut in Settings.
3. **Press ↩** to replace your text with the new version.

Not quite right? Press **← →** to change more or less, **↑ ↓** for another tone, or **⌘R** to try again.

## As little or as much as you like

| | What Buff does |
|---|---|
| **Fix** | Corrects spelling, grammar and punctuation. Your words stay. |
| **Polish** | Smooths out awkward phrasing too. |
| **Rewrite** | Reworks your sentences so they’re clear and flow well. |
| **Reimagine** | Starts fresh with the same message, often shorter. |

Press **⌘D** to see exactly what changed:

<p align="center">
  <img src="docs/images/changes.png" width="820" alt="Corrections marked in the text: removed words in red, new words in green">
</p>

## Make it yours

Choose your usual style, and add your own rules, such as “Use British spelling”. Save your favourites as presets and give each one its own shortcut.

<p align="center">
  <img src="docs/images/settings.png" width="820" alt="The Writing style settings, with scope, tone and custom instructions">
</p>

## Get started

1. **[Download Buff](https://github.com/jannikf/Buff/releases/latest)**, open the `.dmg` file and drag Buff to Applications.
2. **Open Buff.** A short guide helps you allow **Accessibility** access, which Buff needs to read the text you select and paste the new version.
3. **Connect an AI service** in the guide, or later in Settings → Provider. If you don’t have one, [OpenRouter](https://openrouter.ai/keys) is an easy start: create an account, add a little credit and paste your key into Buff.

Buff lives in the menu bar and tells you when there’s a new version.

## Good to know

**What does it cost?** You pay the AI service for what you use. With the recommended model, 1,000 typical rewrites cost roughly $3, or somewhat more if it thinks before it answers. The cheapest recommendations cost well under a dollar. Buff shows an estimate for each model.

**Where does my text go?** Straight to the AI service you chose. Buff sends only the text you ask it to rewrite and your writing rules. Buff has no account or tracking of its own, and your key is stored in the Mac’s Keychain.

**Can I keep everything on my Mac?** Yes. Connect Buff to [Ollama](https://ollama.com) or [LM Studio](https://lmstudio.ai) and your text never leaves your computer.

**Which AI services work?** OpenRouter, OpenAI, Anthropic, Google Gemini, Ollama, LM Studio and others that work the same way as OpenAI’s.

---

Found a problem or have an idea? [Tell us here](https://github.com/jannikf/Buff/issues). Want to build Buff yourself? See the [developer guide](docs/development.md).
