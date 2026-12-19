# Nudgely

A native macOS menu bar calendar. It shows what's next, gets you into meetings on time, and helps you protect the time between them, with gentle, ADHD-friendly focus tools. There's no account, no server and no network: everything comes from the calendars already on the Mac (EventKit).

This is the **main guide** for anyone working on the code, people or AI agents (Claude Code, Cursor, Grok). `.cursor/rules/nudgely.mdc` points here; if the two ever disagree, this file wins, and fix the other one.

## Where things are written down

| File | What's in it |
|---|---|
| `docs/PRODUCT_SPEC.md` | **Source of truth for behaviour.** Features F0–F17, each with "done when" criteria, plus what's out of scope |
| `docs/PROGRESS.md` | What's done, known issues, manual test steps. Update it after each piece of work |
| `docs/ADHD_FEATURES.md` | Tier 1 (built) and Tier 2/3 ideas for ADHD-friendly features |
| `docs/RELEASE.md` | Versioning, how to publish a GitHub Release (tag → workflow), and Developer ID signing and notarization (secrets in the `release` environment) |
| `CHANGELOG.md` | What changed in each version. Add a line under **Unreleased** with every user-visible change |
| `docs/USER_GUIDE.md` | For people using the app: install, permissions, everyday use. Update it when user-facing behaviour changes |
| `CONTRIBUTING.md` | For outside contributors: setup, rules, tests, pull requests. Keep it in step with this file |
| `LICENSE`, `CODE_OF_CONDUCT.md`, `SECURITY.md`, `.github/` | MIT license, conduct, private security reports, issue/PR templates, CI (`./scripts/test.sh` on pull requests) |
| `tmp/` (git-ignored, owner's machine only) | Owner notes that stay out of the public repo: `MANUAL_CHECKLIST.md` (steps only the owner can do), `BUILD_PROMPTS.md`, `review/`, `research/`. It may not exist in your clone |

New feature? Add an `F<n>` section to the spec first, then build it.

## Commands

```bash
brew install xcodegen          # once
xcodegen generate              # after adding/removing files or editing project.yml
./scripts/test.sh              # Core tests (swift test), then app tests (xcodebuild test) — run before calling anything done
./scripts/build.sh             # Debug build only
./scripts/release.sh           # build/Nudgely-<version>-apple-silicon.dmg and .zip + .sha256 (arm64 only; ad-hoc signed unless signing variables are set, see docs/RELEASE.md)
./scripts/homebrew-cask.sh 1.2.3 <dmg sha256>  # print the Homebrew cask for a release
./scripts/version.sh           # print the version (MARKETING_VERSION in project.yml, the only place it's set)
./scripts/bump-version.sh minor  # next version + date the CHANGELOG section (major|minor|patch|X.Y.Z)
open Nudgely.xcodeproj         # work in Xcode
```

- **Run the built app:** `open "$(find ~/Library/Developer/Xcode/DerivedData -path '*/Build/Products/Debug/Nudgely.app' -type d | head -1)"`.
- **Sample data:** add `--args --mock`, or `--mock-stress` for 500 events. Quit the running copy first (`killall Nudgely`).
- **Reset permissions:** `tccutil reset Calendar com.cihatyildiz.nudgely` and `tccutil reset Reminders com.cihatyildiz.nudgely`.
- **Harmless noise:** xcodebuild prints CoreSimulator, CoreDevice and `linkd.autoShortcut` errors on this Mac. They don't fail the build.
- **Inside Claude Code's sandbox:** `swift test` needs `--disable-sandbox`, and builds or git writes may need the sandbox turned off for that command.

## Stack (fixed: don't substitute)

- **Language:** Swift 6 toolchain in **Swift 5 language mode** (`SWIFT_STRICT_CONCURRENCY: minimal`). Mark UI and service types `@MainActor`, and use `@Observable`.
- **Target:** macOS 14+, Apple silicon (Release builds are arm64 only), SwiftUI first. AppKit only where SwiftUI can't do it: `NSPanel` floating windows, `NSStatusItem` images, `NSWorkspace`, the Settings window.
- **Data:** EventKit only, with **one** shared `EKEventStore`.
- **No network:** no `URLSession`, analytics or telemetry. Ask before adding anything that talks to the internet.
- **Project files:** XcodeGen (`project.yml`). **Never hand-edit `*.xcodeproj`**; it's generated and gitignored.
- **Dependencies:** the only one is `KeyboardShortcuts` (sindresorhus). Ask before adding another package.
- **Tests:** Swift Testing (`import Testing`, `@Test`, `#expect`), table-driven where it fits.
- **Sandbox:** App Sandbox is on, with calendars and reminders entitlements, and `LSUIElement` (no Dock icon).

## Architecture

```
Packages/NudgelyCore/   Pure logic. Must NOT import SwiftUI, AppKit or EventKit.
  QuickAddParser        natural-language events ("Lunch tomorrow 12pm @Cafe /work")
  MeetingLinkDetector   Zoom/Meet/Teams/Webex + Safe Links/Google redirect unwrapping
  AlertScheduler, NudgeScheduler, HandledAlertLog   meeting alerts and wrap-up/leave nudges
  FocusPlanner, FocusCommand, FreeGaps              focus sessions that end before the next meeting
  AvailabilityFinder/Formatter, DayHealth, EventOverlaps
  AgendaBuilder, MonthGrid, NextEventSelector, CountdownFormatter, ClockFormat
  EventSearch, CommandMatcher, WorldTime, AgendaText   command bar
  RegexCache            compile each pattern once
App/
  NudgelyApp.swift      MenuBarExtra(.window) + MenuBarLabel
  Services/
    AppModel(.swift, +CommandBar, +Focus)   the @Observable app state; views read only this
    CalendarService     protocol; EventKitCalendarService (real), MockCalendarService (previews/tests)
    EventMapper         EKEvent/EKReminder → Core models
    AlertController     every floating panel: meeting alerts, nudges, focus "time's up", full-screen, samples
    QuickAddController  the command bar panel and its key monitor (↑↓ ↩ Tab Esc)
    SettingsStore       UserDefaults-backed settings
  Features/             Popover/, EventDetail/, QuickAdd/ (command bar), Alerts/, Availability/, Onboarding/, Settings/
  Support/              AuxPanel (NSPanel), MenuBarIcon (date page + time disc), NudgelyChrome/NudgelyColor, SettingsPresenter
Tests/NudgelyTests/     app tests against MockCalendarService
```

## Rules that keep it correct

- **Logic goes in Core with tests.** Core functions take `now: Date` and `calendar: Calendar` as parameters. Never call `Date()` or `Calendar.current` inside Core.
- **Occurrence ids** are `calendarItemExternalIdentifier` plus the start time (`OccurrenceID`). Recurring events share `eventIdentifier`. The same invite can sit on two calendars, so match on `(calendarID, id)` when it matters.
- **Dates:** watch midnight rollover, DST, all-day events (the end is the next midnight in the app, but EventKit stores an end inside the last day), multi-day events, the locale's first weekday, and 12/24 h.
- **Clock times** go through `ClockFormat` / `AppModel.clockString` so the 12/24-hour setting is respected. Don't use `.hour(...)` format styles directly.
- **Declined events:** the user's status comes from the attendee with `isCurrentUser`. Skip declined and all-day events for alerts, nudges, focus planning and gaps.
- **Alerts and nudges** record what they've shown in `HandledAlertLog` (kept until the meeting ends), so midnight or a wake never repeats one. Panels never take the keyboard, except the opt-in full-screen alert.
- **EventKit limits:** no adding invitees and no RSVP for third-party apps. Offer "Open in Calendar" instead.
- **"Next up" is a feature name** (the card at the top, `nextUp`, `NextUpCard`), not the app's old name. Keep it.
- **Adding a setting:** add the property in `StoredSettings`, its `read(...)` line in `init(from:)`, and the accessor on `SettingsStore`. Each key decodes on its own, so old settings never break.
- **UI conventions:**
  - `.nudgelyCard()`, `.nudgelyButtons()` and `CalendarBar` keep the look consistent.
  - `.axName(...)` gives every control an accessibility label and identifier.
  - Respect Reduce Motion and Increase Contrast.
  - Use SF Symbols, not Zoom, Teams or other service logos.
  - Settings pages live in the `SettingsPane` enum, with an icon tile, a header and search keywords.
- **Don't** remove or weaken tests to make them pass, and don't ship `TODO` stubs as finished work.

## Checking UI without the real screen

Screen capture may not be allowed in the agent's environment. To see a view anyway:
1. Add a **temporary** test in `Tests/NudgelyTests/` that hosts the view in an off-screen `NSWindow` with `NSHostingView`, uses `MockCalendarService`, and writes a PNG with `cacheDisplay`.
2. Run only that test with `xcodebuild ... test -only-testing:NudgelyTests/<Name>`.
3. Read the PNGs from `~/Library/Containers/com.cihatyildiz.nudgely/Data/tmp/`.
4. Delete the test and run `xcodegen generate` again.

Off-screen windows aren't "key", so blue (prominent) buttons render grey and materials render solid. That's expected.

## Working with the owner

- Do everything that doesn't need the owner. Leave manual steps (real-calendar testing, signing, accounts, sharing) to them, listed in `tmp/MANUAL_CHECKLIST.md` when it exists (it's git-ignored; never commit it).
- After a change: run `./scripts/test.sh`, update `docs/PROGRESS.md` (and the spec if behaviour changed), then say plainly what was and wasn't verified.
- **GitHub:** private repo `cihatyildiz/nudgely`, branch `main`. Commit or push only when asked.
