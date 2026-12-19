# Nudgely

Native macOS menu bar calendar. It reads the calendars already on this Mac through EventKit. There is no account and no network. The product spec is `docs/PRODUCT_SPEC.md`.

**Just using the app?** Read [docs/USER_GUIDE.md](docs/USER_GUIDE.md): installing, permissions, adding Google or Outlook, and everyday use. This README is for building it from source.

## Prerequisites

- macOS 14 or later. The released app runs on **Apple silicon** Macs (M1 or later) only; Intel Macs can build and test Debug builds.
- Xcode (latest), opened once so the license is accepted
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`

The bundle ID is `com.cihatyildiz.nudgely` (`PRODUCT_BUNDLE_IDENTIFIER` in `project.yml`). Changing it makes macOS ask for calendar access again and starts settings fresh.

## Build and test

```bash
./scripts/test.sh
```

That runs the NudgelyCore unit tests (agenda, links, alerts, quick add, availability), then the app tests in `Tests/NudgelyTests` (mock calendar: access, hiding calendars, quick add, block time, reminders, settings). In Xcode, Product → Test runs the app suite.

## Try it locally

```bash
open "$(find "$HOME/Library/Developer/Xcode/DerivedData" -path '*/Build/Products/Debug/Nudgely.app' -type d | head -n 1)"
```

Nudgely is a menu bar agent, so it has no Dock icon. Click the calendar icon with today's date (it fills in when a meeting is under 5 minutes away). The first launch asks for calendar access. Choose **Grant access** in the popover, then allow it in the system dialog.

- Quit is in the popover footer.
- Settings is the gear in the popover header (⌘,).
- Google, Outlook and Exchange calendars come from macOS: add the account in System Settings → Internet Accounts and turn on Calendars.
- The **command bar** opens with Option-Space, ⌘F in the popover, or the footer's **New** button. Type to create an event or reminder, search your calendar, ask "time in Tokyo", or run an action (join, copy agenda, copy availability, block focus time…). ↑↓ choose, ↩ run, Tab switches event/reminder, Esc closes. If the global shortcut does nothing, change it in Settings → Shortcuts.
- Edit an event from its detail screen (✎ or ⌘E).
- **Focus & Flow:**
  - Focus sessions: type "focus", "focus 25", "just 5" or "focus until standup", or use the Focus buttons. They always end before your next meeting.
  - Wrap-up nudges 5 min before meetings, and travel time per event for "time to leave".
  - A time-disc menu bar icon.
  - Now / Next calm mode (◐ in the header).
  - Everything is set up in Settings → Focus.
- Join the current or next meeting with Command-Shift-J.
- Seeded sample data: `open -a Nudgely --args --mock` (or `--mock-stress` for 500 events). Quit the real app first so you don’t run two copies.

Reset calendar permission:

```bash
tccutil reset Calendar com.cihatyildiz.nudgely
tccutil reset Reminders com.cihatyildiz.nudgely
```

Download the app from [Releases](https://github.com/cihatyildiz/nudgely/releases/latest). To make a release (versioning, `CHANGELOG.md`, tags), see `docs/RELEASE.md`. `./scripts/release.sh` builds the same zip locally.

## Contributing

Contributions are welcome: bug reports, ideas, docs and code. Start with [CONTRIBUTING.md](CONTRIBUTING.md), and please follow the [Code of Conduct](CODE_OF_CONDUCT.md). Report security problems privately as described in [SECURITY.md](SECURITY.md).

## License

Nudgely is released under the [MIT License](LICENSE). The license covers the code, not the Nudgely name or app icon: if you ship your own build or fork, please give it a different name and icon.
