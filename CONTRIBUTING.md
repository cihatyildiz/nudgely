# Contributing to Nudgely

Thanks for wanting to help. Nudgely is a native macOS menu bar calendar: it shows what's next, gets you into meetings on time, and protects the time between them with gentle, ADHD-friendly focus tools. Bug reports, ideas, docs fixes and code are all welcome.

By taking part you agree to follow the [Code of Conduct](CODE_OF_CONDUCT.md).

## Ways to help

- **Report a bug.** Open an issue with the *Bug report* template. Steps to reproduce, your macOS version and which calendar account you use (iCloud, Google, Exchange…) help most.
- **Suggest a feature.** Open an issue with the *Feature idea* template first, before writing code, so we can agree it fits.
- **Fix something.** Issues labelled `good first issue` are small and well scoped. Comment on one to say you're taking it.
- **Improve the docs.** [`docs/USER_GUIDE.md`](docs/USER_GUIDE.md) is for people using the app; this file and [`README.md`](README.md) are for people building it.

Found a security problem? Please don't open a public issue. See [SECURITY.md](SECURITY.md).

## What Nudgely is (and isn't)

A few choices are deliberate. Pull requests that change them will usually be declined, so please open an issue to talk first:

- **No network.** No accounts, servers, analytics or telemetry. Everything comes from the calendars already on the Mac, through EventKit.
- **One dependency.** The only package is [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts). Ask before adding another.
- **Native and small.** SwiftUI first, AppKit only where SwiftUI can't do the job. macOS 14 and later.
- **Gentle.** Alerts and nudges never steal the keyboard (except the opt-in full-screen alert), and every feature respects Reduce Motion and Increase Contrast.
- **What EventKit can't do,** Nudgely doesn't fake: third-party apps can't add invitees or RSVP, so the app offers "Open in Calendar" instead.

[`docs/PRODUCT_SPEC.md`](docs/PRODUCT_SPEC.md) is the source of truth for behaviour. Features are numbered `F0`, `F1`, … each with "done when" criteria. A new feature gets its own `F<n>` section in the spec, agreed in the issue, before it's built.

## Set up

You need macOS 14 or later, a recent Xcode (opened once so its license is accepted), and XcodeGen:

First **fork** the repository: click **Fork** at the top right of [github.com/cihatyildiz/nudgely](https://github.com/cihatyildiz/nudgely). You'll work in your own copy and send changes back with a pull request (see [Pull requests](#pull-requests)). Then:

```bash
brew install xcodegen
git clone https://github.com/<your-username>/nudgely.git
cd nudgely
git remote add upstream https://github.com/cihatyildiz/nudgely.git
xcodegen generate        # creates Nudgely.xcodeproj (it's generated, never committed)
./scripts/test.sh        # core tests, then app tests
open Nudgely.xcodeproj
```

Run the app with sample data so you don't need real calendars:

```bash
killall Nudgely 2>/dev/null
open "$(find ~/Library/Developer/Xcode/DerivedData -path '*/Build/Products/Debug/Nudgely.app' -type d | head -1)" --args --mock
```

Use `--mock-stress` for 500 events. Nudgely has no Dock icon; look for the date in the menu bar.

Run `xcodegen generate` again whenever you add or remove files or edit `project.yml`. Never edit `*.xcodeproj` by hand.

You don't need a paid Apple Developer account to build and run it locally.

## How the code is organised

```
Packages/NudgelyCore/   Pure logic with unit tests. No SwiftUI, AppKit or EventKit.
App/
  Services/             AppModel (the app state views read), CalendarService (EventKit + mock), alerts, settings
  Features/             SwiftUI screens: Popover, EventDetail, QuickAdd (command bar), Alerts, Settings…
  Support/              Panels, menu bar icon, shared styling
Tests/NudgelyTests/     App tests against MockCalendarService
```

[`CLAUDE.md`](CLAUDE.md) has the full map and the detailed rules. It's written for people and AI coding agents alike, so if you use one, point it there.

## Code guidelines

- **Logic goes in `NudgelyCore`, with tests.** Core functions take `now: Date` and `calendar: Calendar` as parameters. Don't call `Date()` or `Calendar.current` inside Core.
- **Swift 6 toolchain, Swift 5 language mode.** Mark UI and service types `@MainActor` and use `@Observable`.
- **Dates are where the bugs live.** Think about midnight, DST, all-day and multi-day events, the locale's first weekday, and 12/24-hour time. Format clock times with `ClockFormat` / `AppModel.clockString`, not `.hour(...)` styles.
- **Skip declined and all-day events** for alerts, nudges, focus planning and free gaps.
- **UI:** use `.nudgelyCard()`, `.nudgelyButtons()` and `CalendarBar` for a consistent look; give every control an accessibility label with `.axName(...)`; use SF Symbols, not Zoom, Teams or other service logos.
- **New setting?** Add it to `StoredSettings`, its `read(...)` line in `init(from:)`, and the accessor on `SettingsStore`, so old settings keep loading.
- Match the style of the code around you. Keep changes focused: one fix or feature per pull request.

## Tests

Tests use Swift Testing (`import Testing`, `@Test`, `#expect`), table-driven where it fits.

```bash
./scripts/test.sh                                   # everything
cd Packages/NudgelyCore && swift test               # core only, fast
```

- New logic comes with tests. Bug fixes come with a test that fails without the fix.
- Don't remove or weaken tests to make them pass.
- App tests use `MockCalendarService`, so they never touch your real calendars.

## Pull requests

All changes reach `main` through a pull request from your fork. Nobody pushes to `main` directly (it's protected). A pull request can only be merged once the **Tests** check passes and the maintainer has approved it (the code owner in [`.github/CODEOWNERS`](.github/CODEOWNERS)).

1. **Start from the latest `main`.** In your clone of your fork:

   ```bash
   git fetch upstream
   git checkout -b fix/alert-snooze upstream/main     # or feature/f18-…, docs/…
   ```

2. **Make your change, with tests.** Keep it to one fix or feature.
3. **Run `./scripts/test.sh`** and make sure it passes.
4. If you changed behaviour, update `docs/PRODUCT_SPEC.md`, and `docs/USER_GUIDE.md` if users will notice. Add a line under **Unreleased** in [`CHANGELOG.md`](CHANGELOG.md) for anything users would notice.
5. **Push the branch to your fork:** `git push -u origin fix/alert-snooze`.
6. **Open the pull request** on GitHub from `<your-username>/nudgely` → `cihatyildiz/nudgely`, base branch `main`. Fill in the template. Screenshots or a short recording help a lot for UI changes, in light and dark mode. Leave **Allow edits by maintainers** ticked so small fixes can be made for you.
7. **CI runs the tests** on your pull request. For your first pull request, a maintainer has to approve the run before it starts; that's a GitHub safety rule for new contributors, not a judgement on your change.
8. **If `main` moves on** before your pull request is merged, update your branch:

   ```bash
   git fetch upstream
   git rebase upstream/main
   git push --force-with-lease
   ```

Commit messages follow a light [Conventional Commits](https://www.conventionalcommits.org/) style: `feat: …`, `fix: …`, `docs: …`, `chore: …`, `test: …`.

A maintainer will review as soon as they can. Small, focused pull requests get merged fastest.

## License

Nudgely is [MIT licensed](LICENSE). By contributing, you agree that your contributions are licensed under the same MIT license.

The MIT license covers the code. It doesn't grant rights to the **Nudgely** name or app icon. If you publish your own build or fork, please give it a different name and icon so people don't confuse it with the official app.
