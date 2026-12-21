# Nudgely progress

## Done

- Accessibility (#9). Added names and identifiers to the remaining alert, event, reminder and settings buttons. Check with VoiceOver that the workday buttons announce the full weekday, that Pin changes to Unpin, and that Snooze announces the duration.

MVP (spec F0–F10) is implemented and the Debug app builds.

- NudgelyCore: agenda, month grid, countdown, menu bar text, meeting-link detection, alert scheduling, quick add, availability, day health. `./scripts/test.sh` runs these tests, then the app suite in `Tests/NudgelyTests` against `MockCalendarService` (access, hidden calendars, quick add, block time, reminder undo, settings). Product → Test runs the app suite.
- EventKit service: one shared store, full calendar and reminders access, create/delete/complete, occurrence ids, hidden calendars filtered in the app layer.
- Menu bar popover: onboarding, empty calendars, month grid, 14-day agenda, event detail, reminders with undo, availability, block time, quick add panel, meeting alert panel.
- Settings: launch at login, menu bar format, week start, 12/24 h, calendars, alerts, working hours, shortcuts, reminders, about 0.1.0.
- App icon: a white lowercase "n" inside an orange time ring on a dark tile (issue #12). Sources and colours in `docs/brand/`; 16 and 32 px use a bolder small version. The menu bar glyph is unchanged (date page and time disc in `MenuBarIcon`).
- `scripts/release.sh` zips a Release build. Notarization is documented in `docs/RELEASE.md` and is not run from here.

### Review fixes (18 Dec)

- Quick add: a bare hour on another day reads 8–11 as morning and 12–7 as afternoon. A range's end is the first reading after its start ("10-12" ends at noon, "9:30-11" at 11:00).
- The 12/24-hour setting now overrides the locale's hour cycle (`ClockFormat`), in the app and in copied availability.
- Availability slots are grouped under day headings.
- Handled meeting alerts are kept until the meeting is over (`HandledAlertLog`), so midnight or a wake doesn't repeat one.
- Date-only reminders are overdue only after their day, and show no "00:00".
- Right-click → Delete asks for confirmation.

### Command bar, search and editing (18 Dec)

- **F11 command bar:** replaces the quick add panel, on the same ⌥Space shortcut, plus ⌘F and the footer's **New** button.
  - It handles create, search, "time in …" and 9 actions.
  - Arrow, Return, Tab and Esc are handled in `QuickAddController`.
  - Event detail and edit open inside the panel.
- **F12 search:** `EventSearch` over a ±1 year pool (`loadSearchPool`), skipping hidden calendars.
- **F13 edit:**
  - `CalendarService.updateEvent` (EventKit `.thisEvent` / `.futureEvents`) and `EditEventView`, from the popover and from the command bar.
  - `CalendarEvent.isRecurring` is new.
  - `defaultEventCalendarID()` makes the calendar pill show macOS's default calendar.
- **Also:** forced 24-hour time keeps the leading zero ("02:30").
- **Tests:** 39 core tests and 18 app tests pass.

### Focus & Flow, ADHD Tier 1 (18 Dec)

- **F14 focus sessions:** `FocusCommand` and `FocusPlanner` in Core; `AppModel+Focus.swift` (start, extend, stop, break, saved across relaunch, optional calendar event, optional Shortcuts); focus card; time's-up panel.
- **F15 nudges:** `NudgeScheduler` (wrap-up, leave soon, leave now); nudge panels in `AlertController`; 15-min menu bar heads-up; travel-time picker in event detail; opt-in full-screen alert.
- **F16 visual time:** `MenuBarIcon.disc`, a time-left bar in the Next up card, free-gap rows (`FreeGaps`).
- **F17 Now / Next mode:** `CalmHome.swift`, a header toggle, pinning one reminder.
- **Also:** a Focus tab in Settings. `createEvent` now returns the new id.
- **Tests:** 43 core tests and 21 app tests pass.

### Rename and docs (18 Dec)

- **Rename:** the app is now Nudgely (`com.cihatyildiz.nudgely`), and the repo is `cihatyildiz/nudgely`.
- **CLAUDE.md:** the main guide for people and agents. The Cursor rule points to it.
- **`docs/USER_GUIDE.md`:** a one-page guide for users covering install, the first-run Gatekeeper step, permissions, Internet Accounts, everyday use, Focus & Flow, settings, limits and troubleshooting. The README links to it.

### Visual pass fixes (18 Dec)

- **Settings menu bar preview:** shows the exact text the menu bar shows (`model.menuBar`), e.g. "now: Design critique, 37m left", instead of a fixed "· 25m". With nothing coming up it builds a sample "Standup" 25 min away through `MenuBarContentMaker`, so the format still matches.
- **Meeting alert key hint:** the corner panel doesn't take the keyboard, so until it's clicked the hint reads "Click the alert to use the keyboard"; once it's key it shows "↩ Join · 1 or 5 to snooze · Esc to dismiss".
- **Checked:** off-screen renders of the popover (light/dark), detail, availability, Now / Next, command bar, Settings and alert. The alert's key state can't be shown off-screen, so the clicked hint is a manual check (step 11).
- **Tests:** 43 core tests and 21 app tests pass.

### Open source prep (18 Dec)

- **MIT license** (`LICENSE`), with a note in `README.md` and `CONTRIBUTING.md` that the Nudgely name and icon aren't covered.
- **`CONTRIBUTING.md`:** ways to help, the project's deliberate limits (no network, one dependency, EventKit only), setup, code layout, code and test rules, pull request steps.
- **`CODE_OF_CONDUCT.md`** (Contributor Covenant 2.1), **`SECURITY.md`** (GitHub private vulnerability reporting).
- **`.github/`:** bug report and feature idea forms, PR template, and a **Tests** workflow that runs `./scripts/test.sh` on a macOS runner for every pull request and push to `main`. Not run on GitHub yet.
- Going public is a manual step for the owner.

### Versioned releases (18 Dec)

- **One version source:** `MARKETING_VERSION` in `project.yml`; `scripts/version.sh` prints it. Semantic Versioning.
- **`CHANGELOG.md`** (Keep a Changelog) with the 0.1.0 entry; pull requests add lines under **Unreleased**.
- **`scripts/bump-version.sh major|minor|patch|X.Y.Z`:** sets the version and dates the changelog section. Tested on a scratch copy (minor, patch, exact, same-version and bad input).
- **Apple silicon only:** Release builds are `ARCHS: arm64`; the zip is `Nudgely-<version>-apple-silicon.zip`, and `release.sh` refuses a build that isn't arm64-only. Debug builds keep default architectures for Intel contributors.
- **`scripts/release.sh`:** reads the version, builds into `build/DerivedData`, takes `BUILD_NUMBER`, checks the built app's version, writes `build/Nudgely-<version>.zip` and `.sha256`. Built 0.1.0 (build 7) locally: 2.7 MB, checksum verified, ad-hoc signed.
- **`.github/workflows/release.yml`:** pushing a `v*.*.*` tag checks the tag matches the version and the changelog, runs the tests, builds the zip and publishes a GitHub Release with notes and install steps. The notes step was run locally; the full workflow first runs on the first tag.
- Docs: `docs/RELEASE.md` (release steps), `docs/USER_GUIDE.md` and `README.md` point to Releases, `CONTRIBUTING.md` and the PR template ask for a changelog line.

### Test clock (18 Dec, issue #3)

- `AppModel(clock:)` takes the current time as a closure, defaulting to the real time. `now`, the minute timer, focus sessions, nudge countdowns, snoozes and sample alerts read it; the start-of-day in `init` uses the settings calendar instead of `Calendar.current`.
- App tests run at a fixed local time (a Tuesday in mid-June, 08:30) through `Harness(now:)`, so they no longer depend on when CI runs. The "every day is a working day" workaround is gone.
- New `WeekendFocusBlockTests`: Thursday evening blocks Friday morning; Friday night and Saturday find no gap; a seven-day work week allows a Saturday block.
- 24 app tests pass, also with `TEST_RUNNER_TZ` set to Pacific/Kiritimati (UTC+14) and America/Adak (UTC−10).
- Still on the real clock: SwiftUI views that show live countdowns (`TimelineView`, the alert's `shownAt`) and `EventKitCalendarService`/`EventMapper`, which only run against real calendars.

### Developer ID signing and notarization (18 Dec, issue #4)

- `scripts/release.sh` signs with Developer ID when `DEVELOPMENT_TEAM` is set, checks the signature (team, hardened runtime, timestamp, no `get-task-allow`), and notarizes, staples and checks `spctl` when the `NOTARY_*` variables are set. `REQUIRE_NOTARIZATION=1` makes a missing piece fail instead of falling back to ad-hoc.
- The Release workflow runs in a `release` environment limited to `v*` tags, loads the certificate into a temporary keychain and deletes it afterwards. Release notes and `docs/USER_GUIDE.md` drop the "Open Anyway" steps (kept for 0.1.0); `docs/RELEASE.md` explains the setup.
- **Disk image:** `release.sh` also builds `Nudgely-<version>-apple-silicon.dmg` (app + Applications link), signed, notarized and stapled when signing is on. Homebrew is deferred; a cask needs its own tap until the project passes Homebrew's notability check, and Homebrew 7 makes users `brew trust` third-party taps.
- Tested: the unsigned path still builds an arm64 zip and a DMG that mounts with the app and an Applications link; both guard checks fail with clear messages. Not tested yet: an actual signed and notarized build, which needs the owner's certificate and API key.

### Release 0.1.1 (18 Dec)

- Version bumped to 0.1.1 (`bump-version.sh patch`). The six signing secrets are set in the `release` environment. The `v0.1.1` tag run was the first real signed, notarized build and it succeeded.
- **Verified from the published assets:** checksums match; `spctl` accepts the DMG and the app ("Notarized Developer ID"); both are stapled; the app is hardened-runtime, timestamped, arm64 only, version 0.1.1. Not yet checked: opening the download on a clean Mac in a browser (issue #4's "Done when").

## In progress

Nothing in code. Creating, deleting, and completing items in the real Calendar and Reminders apps is still a manual pass.

## Next

Use the relaunched app against this Mac’s calendars. Confirm grant access, Quick add save, Delete, reminder completion, and a two-minute meeting alert. Do not add out-of-scope features (Google/Microsoft APIs, RSVP, invitees, network).

## Known issues

- Debug builds and local Release builds are ad-hoc signed (`CODE_SIGN_IDENTITY = -`). Published releases are signed and notarized by the Release workflow (since 0.1.1, issue #4); 0.1.0 is not.
- `xcodebuild` prints a CoreDevice plug-in fault and “CoreSimulator is out of date” on this machine. The macOS target still builds.
- Default Quick add shortcut is Option-Space. The App Sandbox on this macOS can ignore Option unless Command or Control is also held. The footer button still opens the panel. Change the shortcut in Settings if the global key does nothing.
- In a menu bar popover, SwiftUI does not publish a button’s accessibility title. Controls set `accessibilityIdentifier` to the same words as the label. VoiceOver was not run.
- Idle memory of the Debug app was 75 MB before the popover opened. With 500 events on screen it was 104 MB. Rebuilding the agenda for those 500 events took 18 ms. Opening the popover through System Events took 507 ms, which includes the automation round trip.
- Reminders need the reminders entitlement, which is in `Nudgely.entitlements` in addition to the calendars entitlement the spec names. Without it a sandboxed app cannot read reminders.

## Manual test steps

1. Quit any running Nudgely (`killall Nudgely`).
2. `./scripts/test.sh`
3. Open the Debug app (command in `README.md`).
4. Confirm there is no Dock icon. Click the menu bar icon.
5. **Grant access**, allow Calendars in the system dialog, and confirm today’s events appear without relaunching.
6. Deny once on a reset install (`tccutil reset Calendar com.cihatyildiz.nudgely`) and confirm the recovery screen and **Open System Settings**.
7. Click a day, use arrow keys, open an event, Join, Copy meeting link, Open in Calendar, Delete.
8. Create an event in Calendar.app and confirm the agenda updates. Create one from Quick add and confirm it appears in Calendar.app.
9. Turn on reminders in Settings, complete one, Undo, and confirm Reminders.app.
10. Copy availability, Block a slot, and confirm the new focus event and the day health line.
11. Put a meeting two minutes out with a Zoom link and confirm one alert, snooze, and dismiss. The hint reads "Click the alert to use the keyboard"; click the alert and confirm it changes to the ↩ / 1 / 5 / Esc hint and those keys work.
12. Command-Shift-J joins a meeting inside 10 minutes, or shows “No meeting soon”.

## Spec §5 audit

| Item | Result |
|---|---|
| F0 shell builds, menu bar icon, no Dock icon, Quit | Popover measured 360×600 on the mock calendar |
| F1 grant / deny / no calendars, no relaunch after grant | Untested on a reset install this pass |
| F2 glance, month, agenda, detail | Mock pass opened Standup and showed Back, Join, Copy meeting link, Open in Calendar, Delete. Month grid takes focus when the popover appears |
| F3 menu bar label and 30 s clock | Live mock label read “Standup, 11h …”. Core tests pass |
| F4 link detection and join | 22 fixtures pass. Join is on the detail screen. The click was not followed into a browser |
| F5 alert schedule and floating panel | Scheduler tests pass. A real two-minute alert was not created |
| F6 quick add | Panel opened at 520×228 (196 pt of content plus the title bar). Saving into Calendar.app untested |
| F7 reminders | Built. Completion in Reminders.app untested |
| F8 copy availability | Formatter tests pass. Clipboard from the panel untested |
| F9 block time and day health | Mock day-health line read. Creating the focus event is covered against the mock service |
| F10 settings | Settings opened from the gear at 520×532. Launch at login untested |
| Popover under 150 ms with 500 events | Agenda rebuild 18 ms. System Events click round trip 507 ms |
| Idle memory under 80 MB | 75 MB idle. 104 MB with the 500-event popover open |
| Accessibility labels, Reduce Motion, Increase Contrast | Labels and identifiers are set. Contrast thickens the calendar bar and card edge. Scroll and the availability switch honor Reduce Motion. VoiceOver untested |
| System Settings and Calendar links | Confirmed on this Mac: window titles Calendars, Internet Accounts, Login Items & Extensions. `ical://ekevent/<id>?method=show&options=more` launches Calendar |
| No network | Pass by construction: no URLSession or third-party API |

## Suggested commit

```
feat: ship the Nudgely menu bar MVP

Agenda, alerts, quick add, reminders, availability, and settings, with the popover keyboard path and the sizes checked on this Mac.
```
