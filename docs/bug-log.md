# Bug log

Bugs the user found in a released version, newest first. Each bug has what the user saw, what they expected and a hypothesis about the cause. A hypothesis is the current understanding: it's checked and confirmed before the fix.

## 0.14.0 (2026-11-21)

### 6. The Russian name of British English is too long

What the user saw: with the interface in Russian, the panel's language pop-up lists «Английский (Великобритания)». The name is the longest item in the menu by far and reads heavily next to «Английский (США)». Screenshot: `evals/private/bug-log/6-language-menu-ru.png`.

Expected: the English variants have short names in every interface language. In Russian, «Английский (UK)» or a similar short form.

Hypothesis: the Core String Catalog (Packages/CyranoCore/Sources/CyranoCore/Localizable.xcstrings) translates "English (UK)" with the full country name: «Английский (Великобритания)» in Russian and "Inglés (Reino Unido)" in Spanish. The English source uses the short form, and the translations didn't keep it.

### 7. The header row doesn't fit the panel in Russian

What the user saw: with the interface in Russian, the row of pop-ups at the top of the panel touches the left edge of the window: «Сообщение» has no margin before it. The row looks wider than the window. Screenshot: `evals/private/bug-log/6-language-menu-ru.png`, the same as bug 6.

Expected: the header row fits the panel with its usual margins in every interface language. The panel can be a little wider than now.

Hypothesis: the panel has a fixed width, `PanelLayout.width` = 520 (Packages/CyranoCore/Sources/CyranoCore/Panel/PanelLayout.swift). It was chosen for the English labels. The Russian labels and the long language name from bug 6 make the row wider than 520, and SwiftUI centers the overflowing row and cuts both edges.

### 8. The fill under struck-through words makes the card noisy

What the user saw: in the card, the fill runs under the whole change, the struck-through old words and the new words together. With several changes in a sentence, half the text is filled, and the new wording is hard to pick out. Screenshot: `evals/private/bug-log/8-struck-fill.png`.

Expected: the struck-through words keep the change's underline and have no fill. The fill stays only under the new words, so the eye finds the corrected text first.

Hypothesis: this follows the decision in bug 2, "the line and a fill … run under the whole changed block, the struck-through old words and the new words together". `VersionCard.attributes` (App/Cyrano/Panel/VersionCard.swift) gives every piece of a change `ChangeMark.text`, the line and the fill, and adds the strikethrough to the removed piece on top.

### 9. Two changes merge into one

What the user saw: in Spanish, Version 1 changed «piensa una persona» to «por favor, piensa en una persona». The list showed one change, `piensa → por favor, piensa en`, with one reason that covers both: the grammar of «pensar en» and «por favor» added for politeness. The grammar fix and the politeness can't be rejected one without the other. Screenshot: `evals/private/bug-log/9-merged-changes.png`.

Expected: edits with different reasons are separate changes, each with its own mark, reason and ✕. Here «por favor,» is a style change and «en» an error.

Hypothesis: TextDiff merges changes separated by at most one unchanged word (Packages/CyranoCore/Sources/CyranoCore/Diff/TextDiff.swift). Adding «por favor,» and adding «en» are two insertions around the unchanged «piensa», so they become one change. Explain then gets one change and writes one reason for it.

### 10. A rewritten text is shown as a diff

What the user saw: in the dialog, the user asked to rewrite the message so a colleague understands the question. Version 2 rewrote most of the text. The card showed it word by word: almost every word underlined and filled, struck-through sentences between the new ones. The list split it into three style suggestions, each a long block of old and new text cut at words that happened to match, with reasons such as "Se opta por una pregunta inicial más específica sobre Lambda". The new text couldn't be read, the blocks meant nothing, and ✕ on one of them would leave a mix of old and new sentences. Screenshot: `evals/private/bug-log/10-explained-rewrite.webp`.

Expected:
- The feed keeps the text the user checked as its first card, "Original text", above Version 1 and the dialog. Every version has the text it came from above it.
- When less than 40% of a version's words changed, the card shows the diff, the list of changes and their reasons, as now. A small edit asked for in the dialog, such as "make it more polite", shows what made it more polite.
- When 40% or more changed, the card shows the new text plainly, with no marks, list, ✕ or reasons, and its summary line says "Rewritten". VoiceOver says the version is rewritten.
- The rule is the same whatever made the version: a check, a recheck or the dialog.

Hypothesis: the card shows a word diff for every version except a translation (`Version.Edit` in Packages/CyranoCore/Sources/CyranoCore/Session/Feed.swift), however much of the text changed, and `ProofreadingSession.addVersion` runs Explain on every such diff. The card "Text to check" shows only while the feed is empty (App/Cyrano/Panel/FeedView.swift), so after Version 1 the checked text is on screen only as the struck-through words of that version.

### 11. The About window looks unfinished

What the user saw: the About window centers the icon, the name, the version and the copyright, and puts the credits between them as a left-aligned block of "Label: value" lines in small type. The license is there twice, "Licencia: MIT" in the credits and "Licencia MIT" in the copyright. The source and the docs are plain text. Next to the system's About This Mac, the window looks thrown together. Screenshot: `evals/private/bug-log/11-about-es.png`.

Expected:
- The window is as tidy as the system's About This Mac: everything centered, one clear order from the name down, secondary text in the secondary color, each fact once.
- The source and the docs are links that open in the browser.
- The window tells where the name comes from, in one or two sentences: Cyrano de Bergerac wrote letters for Christian, so he literally helped another person say it beautifully.

Hypothesis: `AboutCredits` (App/Cyrano/WindowPresenter.swift) builds the credits as plain lines with no paragraph style, so the standard About panel shows them left-aligned, in `labelColor`, 11 pt, while it centers everything else. The license line repeats `NSHumanReadableCopyright` (App/Cyrano/InfoPlist.xcstrings), which the panel shows under the credits. The lines carry no `.link` attribute.

## 0.12.0 (2026-11-08)

### 5. A change marked as an error turns into style

What the user saw: right after the diff showed, every change had a green fill and a green underline, the error mark. When the explanations arrived, some of them turned blue, style. A change shown as an error became a style suggestion.

Expected:
- Until the category is known, while Explain runs or after it failed, the changed block has a light graphite fill and a thick solid graphite underline. When the reason arrives, the mark turns into the solid green line of an error or the dashed blue line of style. A change with no reason keeps the graphite mark.
- The graphite line keeps at least 3:1 against the card and its own fill in both themes and with Increase Contrast, and the text on the fill keeps 4.5:1, struck-through words too.
- VoiceOver calls such a change a "change", then "error" or "style suggestion" once the reason arrives. The summary says "Explaining…" meanwhile. The list's `old → new` underline follows the same rule.

Hypothesis: `ChangeKind.init(_ reason:)` (Packages/CyranoCore/Sources/CyranoCore/Panel/PanelText.swift) turns a missing reason into `.error`: "Until its reason arrives, a change counts as an error". The card and the list mark every change by it, so before Explain answers, and for good when it fails (`.unavailable`), every change gets the error mark. The summary counts a change without a reason as a fix for the same reason.

### 4. A click on the Dock icon opens onboarding

What the user saw: with a proofreading panel open, a click on Cyrano's Dock icon opened the onboarding window, though sign-in and both permissions were done long ago.

Expected:
- Cyrano is an ordinary app: while it runs, it has a Dock icon, a place in ⌘Tab and its menus, with or without a window open. The menu bar icon is an extra the user can hide.
- A click on the Dock icon and launching the app again are the same event for the app, and both do the same thing. With a window of Cyrano open, they bring it forward, the proofreading panel first, and a minimized window comes back. With no window open, they open Settings.
- Launching Cyrano, by hand or at login, opens no window once the first setup is done; the Dock icon shows that it runs. Closing the last window leaves Cyrano running; ⌘Q quits it.
- Onboarding appears until the user presses Done once, and never after that; everything it offers is in Settings. After Sign Out, Settings → Account offers to sign in again. Onboarding says so: it welcomes the user, sets up what Cyrano needs, and tells them that later changes are in Settings.

Hypothesis: there are three causes.
- `applicationShouldHandleReopen` (App/Cyrano/CyranoApp.swift:58) always calls `showOnboarding()`. It dates from 0.1, when Cyrano had no Dock icon and the only way to reach it was to launch the app again with the menu bar icon hidden. Package 23 gave Cyrano a Dock icon while its windows are open, and a click on that icon goes to the same handler.
- Cyrano is an agent (`LSUIElement`, 02 T5): with no window open, the menu bar icon is the only sign that it runs. The system hides menu bar icons when the menu bar is crowded or the user turns them off, so a running Cyrano can be invisible. AppPresence switches the app to a regular one only while a window is open.
- With no window open, AppKit marks Cyrano for automatic termination: macOS counts it as quit and may end it, and ⌥⌘G with it, and a click on the Dock icon can reach no one.

### 3. A correct phrase is marked as an error, and the dialog says it's style

What the user saw: Version 2 changed `join` to `make it to` in "I can't join the party". The list marked it ● with a green highlight, which means an error, with the reason "'join the party' sounds unnatural here". Asked in the dialog whether it was style or grammar, the model answered that it's a style change. "I can't join the party" is correct English, so the card is wrong and the dialog is right.

Expected: a change that replaces correct, natural wording is style. The card and the dialog give the same category for the same change.

Hypothesis: package 21 added a line to the Explain prompt, "Wording a fluent speaker wouldn't use is an error, `wordChoice`, even when it is grammatical". It lets Explain call a correct, natural phrase unnatural and label its replacement an error. The eval shows the same pattern: in `meaning-02` the original `two times` is correct, and Terra and Luna label `two times` → `twice` as `wordChoice` in 2 of 3 runs (04 §5.3). Explain and the dialog judge the same change in separate calls, so the card and the dialog can disagree.

### 2. The list of changes and the text mark error and style differently

What the user saw: in the text, an error is highlighted green and a style change blue. In the list of changes, every marker is grey, and an error differs from a style change only by shape, ● and ◇. So the list uses a sign the text doesn't use, and lacks the one it does.

Expected: one mark tells an error from style everywhere, a thick underline. An error has a solid green line, a style change a dashed blue one, so the line type carries the category without color. In the text, the line and a fill a few steps lighter than it run under the whole changed block, the struck-through old words and the new words together, so a removed word is marked too. The fill only shows where the change is; the line tells the category, so the fill is light enough to keep the text on it readable. In the list, it's under the change itself, `тогда → Тогда`, and the bullet is an ordinary list bullet that carries no category. The lines stay readable in the light and dark themes and with Increase Contrast.

Hypothesis: the shapes have differed since the list appeared, while both places also used color. Package 23 measured the green and blue markers below 3:1 against the card and made them grey (`.foregroundStyle(.secondary)` in App/Cyrano/Panel/VersionCard.swift), and left the shapes as the only difference. The text highlight kept its color (`systemGreen` and `systemBlue` backgrounds in the same file).

### 1. ⌘↩ sends a stale message

What the user saw: typed a message in the dialog field and pressed ⌘↩. The bubble showed only "п", the first letter; the rest of the text was gone. The message had to be typed again and sent with the mouse.

Expected: ⌘↩ sends what is in the field at the moment it's pressed, the same as a click on Send, whether the text was typed, dictated or pasted.

Hypothesis: `PanelController.action` (App/Cyrano/Panel/PanelController.swift:44) copies `draft` into `message` when the action is built, and the closure sends that copy. The menu item Proofreading → Send (App/Cyrano/Panel/PanelAction.swift) is built from this action, and SwiftUI rebuilds menu commands only when something they read changes. That happened once, when the first letter made Send enabled, so the menu kept "п". ⌘↩ goes to the menu item before the button, so it sent "п" and cleared the field. The Send button builds its action on every render, so a click sent the full text.
