# Changelog

All notable changes to Nudgely are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/):

- **MAJOR** (1.0.0 → 2.0.0): big or breaking changes, such as dropping a macOS version.
- **MINOR** (0.1.0 → 0.2.0): new features.
- **PATCH** (0.1.0 → 0.1.1): bug fixes only.

Add a line under **Unreleased** in the same pull request as your change. Group lines under `### Added`, `### Changed`, `### Fixed` or `### Removed`.

## [Unreleased]

### Fixed

- Alert, reminder, event and settings buttons now expose accessibility names and identifiers. Workday controls announce the full weekday instead of just the first letter.

## [0.1.1] - 2026-12-18

### Changed

- New app icon: a lowercase "n" inside a time ring.
- Releases are signed with a Developer ID and notarized by Apple, so the app opens without the "Open Anyway" step.

### Added

- A disk image (`.dmg`) download: open it and drag Nudgely onto Applications.

## [0.1.0] - 2026-12-18

The first public release. Requires a Mac with Apple silicon (M1 or later) and macOS 14 or later; Intel Macs aren't supported.

### Added

- Menu bar calendar with a "Next up" card, today's agenda, free gaps between meetings and a month view, from the calendars already on the Mac (EventKit). No account, server or network.
- Meeting alerts 1 minute before calls with Join and Snooze; Zoom, Google Meet, Teams and Webex links are found automatically, including inside Outlook Safe Links.
- Command bar (⌥Space): create events and reminders in plain language, search, "time in Tokyo", and quick actions.
- Edit and delete events, with "this event" or "all future events" for repeating ones.
- Availability: copy your free time as text, or block a slot.
- Focus & Flow: focus sessions that end before your next meeting, wrap-up and time-to-leave nudges, a time-disc menu bar icon, and a calm Now / Next mode.
- Reminders next to events, with one-click complete and undo.
- Settings for the menu bar, calendars, alerts, focus, availability, reminders and shortcuts; 12/24-hour time and week start.
