# Wireframes

The visual part of the UI spec. The text and rules are in [05-ui.md](../specs/05-ui.md); here is what it looks like and how to use it in development.

Wireframes record the original intent, and the specs are the reference: the wireframes still show Insert and keyboard shortcuts inside the panel (05 §2.9), "More Languages…" in the language pop-up, ● and ◇ before the changes in the list, where the app now draws the change's underline, older texts such as "Looks good", onboarding without its welcome, and placeholders such as `{tone}` in the prompt editor, where the app now adds the settings after the Proofread text (02 M8).

## Where things are

| What | Where | What for |
|---|---|---|
| Live canvas | [Cyrano UI wireframes](https://claude.ai/artifact/WC2VDYDdgmstvtfedoeizC) (private) | Look, click the interactive artboards, leave notes and comments |
| Artboard sources | `*.dc.html` in this folder | Versioned in git together with the spec; they show the exact sizes, texts and states |
| Canvas layout | `canvas.json` | Positions and names of the artboards |

Sync rule: edits are made on the canvas, then the sources are copied here, and [05-ui.md](../specs/05-ui.md) is updated in the same commit. If a wireframe and the spec disagree, the spec wins.

## Artboards → spec → SwiftUI

| Artboard | Interactive | 05-ui section | SwiftUI views in `App/Cyrano` |
|---|---|---|---|
| `Main.dc.html` — proofreading panel | yes: Context, screenshots, expanding changes, Never Change, language, input field and Send, dark theme (Tweaks) | §2.1–2.7, §2.9 | `ProofreadingView` (`PanelHeader`, `Composer`, `StatusLine`), `ContextBar`, `FeedView` (`Bubble`), `VersionCard` (`ChangeList`) |
| `States.dc.html` — panel states | no | §2.8 | `ActivityRow` and `ErrorRow` in `FeedView`; the ⚠ icon in `PanelHeader` |
| `Onboarding.dc.html` — first launch | yes: steps, sign-in, permission | §1 | `OnboardingView` |
| `MenuBar.dc.html` — menu bar icon's menu | no | §4 | the `MenuBarExtra` content in `CyranoApp` |
| `Settings.dc.html` — settings | yes: tabs, toggles, dictionary search, prompt editor | §5 | `SettingsView` + `GeneralPane`, `StylePane`, `DictionaryPane`, `PromptsPane`, `AccountPane` |
| `About.dc.html` — About window | no | Screen map | the standard About panel (`orderFrontStandardAboutPanel`) with `AboutCredits` |

## Moving to SwiftUI

A wireframe is a sketch; we take its structure and texts and leave pixel-exact copying aside. When implementing:

- Colors are system ones, instead of the hex values from the wireframe: panel background `windowBackgroundColor`, cards `controlBackgroundColor`, secondary text `secondaryLabelColor`, separators `separatorColor`, accent `accentColor`. Diff marks are in 05 §2.4: a thick underline, solid green for errors and dashed blue for style (solid graphite until the category is known) under the whole changed block, its struck-through and its new words, and a light fill under its new words alone; removed text is struck through in the label color at 60%.
- Controls are standard: pop-up buttons in the header (05 §2.3), `Toggle` (switches in Settings), `Form` with the `.grouped` style (Settings), `Table` (dictionary), `TextEditor` (dialog field, Context, prompt editor), `KeyboardShortcuts.Recorder` (keyboard shortcuts).
- Sizes are regular system ones: controls 22 pt high, Settings rows 40–44 pt, panel width 576 pt, version text font 14 pt, everything else 13 pt system.
- Texts are copied from the wireframe as they are (they're already in title case / sentence case per the HIG, 05-ui §6).
- Behavior comes from 05-ui: the interactivity in the wireframe's JS only imitates it.

## Next

The SwiftUI views exist, and the wireframes stay as the original intent. No screen has a `#Preview` yet; when one gets it, it uses the same data as the wireframe (the example with Ravi, Version 1 / Version 2, "Is this polite?").
