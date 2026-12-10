# Cyrano

A native macOS app that checks and improves the short messages you write in any app: chat messages, emails, comments. It works through your ChatGPT subscription with the official Sign in with ChatGPT.

## Status

Cyrano is in active development. I build it alone and, so far, for my own daily use: it's a preview at version 0.15, and the interface and behavior still change from release to release.

There is no download. [Releases](https://github.com/dimdasci/cyrano/releases) carry release notes only, without an app. The app isn't signed with a Developer ID or notarized yet, so the only way to run it is to build it from source with Xcode on your own Mac, see [Building and running](#building-and-running). You need macOS 27 on Apple Silicon, Xcode 27 and a ChatGPT Plus or Pro subscription.

What you can do today: read the code and the docs, build Cyrano and use it with your own ChatGPT account, and follow the release notes to see what changes. What's planned is a Developer ID signature, notarization and a release pipeline that puts a ready app into each GitHub Release, with automatic updates (package 15 in [docs/plan.md](docs/plan.md)). There are no dates for it.

## What it does

You write a message in any app and press ⌥⌘G. Cyrano takes the selected text or the whole field and opens the Proofreading panel next to it. If the text came from an app window, Cyrano reads a screenshot of that window and fills Context with who you're writing to, in which language, what about and how formally. You can edit Context, add images and correct the text before you press Check.

The check gives Version 1: the corrected text with every change underlined, solid green for an error and dashed blue for style, and below it the list of changes with a short reason for each. The text you checked stays at the top of the feed as "Original text". A version that changes 40% or more of the words shows as a rewrite, plain text marked "Rewritten". You can reject a single change, change the text type, tone, level or output language in the header, or carry on in the dialog below: ask why something changed, give a fact the text should reflect, ask for a shorter or more formal version. Every new version is a numbered card with its own Copy button. Cyrano never types into other apps: you copy the version you want and paste it yourself.

Along the way:

- The "Never change" dictionary keeps names and terms as you write them, and fixes their misspellings.
- Settings → Prompts shows the prompts Cyrano sends to the model, lets you edit them and brings back the built-in ones.
- Every function works with VoiceOver and with the keyboard alone.
- The interface is in English, Spanish (Spain) and Russian, following the language order in System Settings, or the one picked in Settings → General → Language; the reasons for changes come in the same language.

The text, the context and the screenshots go only to OpenAI, with `store: false`. Cyrano keeps no history of checks and sends no telemetry.

### Choosing models

Settings → General has a model for each of three operations: reading context from the window, the check and the dialog, explanations. The defaults are what our evals favour ([docs/specs/04-prompts.md](docs/specs/04-prompts.md) §5, measured 2026-11-06):

| Operation | Default | Why | When to pick another |
|---|---|---|---|
| Read context | gpt-6.1-terra | Reads every eval window right, like Sol, and was the only model that never took more than 10 s in our runs, while you wait before Check | Sol reads as well but is slower; Luna sometimes returns only the name |
| Proofreading: the check and the dialog | gpt-6.1-sol | The steadiest on real messages and in the dialog: 67–68 of 70 cases and every dialog turn | Terra replies about a second faster in the dialog and slips more often on real messages; Luna is the fastest and the weakest on real messages |
| Explanations | gpt-6.1-sol | Labels errors and matters of taste right in 233 of 234 cases, and in our runs didn't call an optional point a rule | Luna gives the reasons about a second sooner and now and then calls an optional point a rule |

On the same work the three models spend the same number of tokens, so the choice changes speed and quality rather than tokens. We haven't measured how your ChatGPT plan counts each model toward its usage limit.

## Building and running

Requirements:

- macOS 27+ on Apple Silicon, Xcode 27+
- A ChatGPT Plus or Pro subscription: Cyrano uses your plan's limits and needs no API key

First create a local signing identity:

```bash
scripts/make-signing-identity
```

The script creates a self-signed certificate "Cyrano Local Signing" in your login keychain, once per Mac, and writes `App/Signing.local.xcconfig`, which isn't in git, so run it again in every new clone. Without it Xcode signs the app ad-hoc: Cyrano still runs, but macOS ties the Accessibility permission to that one build and asks for it again after every rebuild.

Then build and run in Xcode:

```bash
open App/Cyrano.xcodeproj    # Cyrano scheme, Run
```

Or from the terminal:

```bash
xcodebuild -project App/Cyrano.xcodeproj -scheme Cyrano -derivedDataPath .build/xcode build
open .build/xcode/Build/Products/Debug/Cyrano.app
```

On first launch onboarding shows one window: Continue with ChatGPT, which signs you in in the browser, the Accessibility permission, context from the window with the Screen Recording permission, and the shortcut. After Done, Cyrano stays in the Dock without a window: ⌥⌘G in any text field opens the Proofreading panel, and a click on the Dock icon opens Settings.

## Development

Start with [docs/README.md](docs/README.md): it lists the specs, the plan and the reading order. Changes reach `main` only through a pull request.

Core tests:

```bash
cd Packages/CyranoCore && swift test
```

Code quality check before a commit (tools and thresholds are in [docs/quality.md](docs/quality.md)):

```bash
brew install swiftlint periphery && npm install -g jscpd
scripts/check
```

Eval of reading context from a screenshot, with the same code the app uses (cases and format are in [evals/context/README.md](evals/context/README.md)):

```bash
swift build --package-path Packages/CyranoCore --product cyrano-eval
Packages/CyranoCore/.build/debug/cyrano-eval context evals/context/cases.json
```

Eval of fixes: Fix, Explain and the dialog, with the same code the panel uses. The runner writes a report, the agent grades it and settles disputed cases with the user ([evals/fix/README.md](evals/fix/README.md)):

```bash
Packages/CyranoCore/.build/debug/cyrano-eval fix evals/fix/cases.json gpt-6.1-sol > evals/private/fix-runs/gpt-6.1-sol.md
```

Releases:

```bash
scripts/release 0.16.0    # on main: a PR with the version and release notes; after the merge CI tags and publishes the release
```

What changed in each version is in [CHANGELOG.md](CHANGELOG.md). Versions, the changelog, the release procedure and distribution are in [docs/releases.md](docs/releases.md).

## Repository layout

```
docs/                          spec, plan, wireframes, research (start with docs/README.md)
Packages/CyranoCore/           Swift Package: OpenAI client, sign-in, prompts, diff, dictionary, settings, tested without UI; the cyrano-eval runner
App/                           Xcode project of the app: UI, Accessibility, hotkeys, windows
evals/                         eval cases for testing prompts on ChatGPT models
scripts/check                  code quality check: format, build, tests, linter, duplicates, dead code, translations
scripts/make-signing-identity  local signing identity for builds on your Mac
scripts/release                releasing a version, see docs/releases.md
```

## License

MIT © 2026 Dim Kharitonov. See [LICENSE](LICENSE).
