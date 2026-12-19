# Nudgely: MVP Product Spec

> **Name:** Nudgely (bundle ID `com.cihatyildiz.nudgely`). It was called "Nextup" during early development, and was renamed on 18 Dec 2026 because several Mac menu-bar calendars already use "Next Up".
>
> This is the single source of truth for the AI agents.

---

## 1. Product in one sentence

A native macOS menu bar app that shows **what's next today**, gets you **into meetings on time**, and helps you **protect the time between them**, all without an account or a server.

### Positioning (vs. existing menu bar calendars)
Most menu bar calendars answer *"what's next?"*. Nudgely also answers *"how should I spend today?"*. The two MVP features that set it apart are:
1. **Copy my availability:** turn free slots into pasteable text, with time zones.
2. **Block time:** turn a free slot (or a reminder) into a focus event in one click.

### Originality rule
Nudgely is an original product. Do **not** copy the name, text, icon, screenshots or visual design of any existing app (e.g. Dot, Fantastical, Itsycal, Dato). Use the visual language described in §7.

---

## 2. Target users
- **Managers and founders in back-to-back meetings:** never be late, join in one click.
- **Engineers and makers in deep work:** a glanceable countdown and an alert that's hard to miss.
- **People with several calendars** (work Exchange/Google plus personal iCloud): one merged view.

---

## 3. Platform and constraints

| Item | Decision |
|---|---|
| OS | macOS 14 Sonoma or later (gives `@Observable`, the new EventKit access APIs and `SMAppService`) |
| Language | Swift, **Swift 5 language mode** (Swift 6 toolchain is fine). Use `@MainActor` on UI and service types |
| UI | SwiftUI first. AppKit only for things SwiftUI can't do (floating `NSPanel`s) |
| Data | Apple **EventKit** only: `EKEventStore`, `EKEvent`, `EKReminder`. Accounts come from macOS System Settings → Internet Accounts |
| Network | **None** in the MVP. No analytics, no telemetry, no server |
| App type | Menu bar agent app (`LSUIElement = YES`, no Dock icon) |
| Sandbox | App Sandbox ON, with the `com.apple.security.personal-information.calendars` entitlement |
| Dependencies | Only [`sindresorhus/KeyboardShortcuts`](https://github.com/sindresorhus/KeyboardShortcuts) via SPM. Nothing else without asking |
| Project gen | **XcodeGen** (`project.yml`). The `.xcodeproj` is generated and never edited by hand |

### Known EventKit limits (accept them, don't fight them)
- Third-party apps **can't add invitees** or **RSVP**. Show an "Open in Calendar" action instead.
- The app can't create Zoom or Meet links. It only detects existing ones.
- Alerts only fire while the Mac is awake and the app is running.

---

## 4. Architecture

```
Nudgely/
├── project.yml                 # XcodeGen spec
├── scripts/
│   ├── build.sh                # xcodegen generate && xcodebuild build
│   └── test.sh                 # swift test in Packages/NudgelyCore + xcodebuild test
├── Packages/
│   └── NudgelyCore/             # Pure Swift package: NO SwiftUI, NO AppKit, NO EventKit imports
│       ├── Sources/NudgelyCore/
│       │   ├── Models/         # CalendarEvent, ReminderItem, CalendarInfo, TimeSlot
│       │   ├── MeetingLinkDetector.swift
│       │   ├── QuickAddParser.swift
│       │   ├── AlertScheduler.swift
│       │   ├── AvailabilityFinder.swift
│       │   ├── AvailabilityFormatter.swift
│       │   ├── DayHealth.swift
│       │   └── CountdownFormatter.swift
│       └── Tests/NudgelyCoreTests/   # Swift Testing (`import Testing`)
└── App/
    ├── NudgelyApp.swift         # @main, MenuBarExtra(.window)
    ├── Services/
    │   ├── CalendarService.swift          # protocol
    │   ├── EventKitCalendarService.swift  # real implementation
    │   ├── MockCalendarService.swift      # previews + UI dev
    │   ├── AlertController.swift          # owns timers, shows panels
    │   └── SettingsStore.swift            # UserDefaults-backed @Observable
    ├── Features/
    │   ├── MenuBar/     # label (icon + next event + countdown)
    │   ├── Popover/     # header, month grid, agenda, footer
    │   ├── EventDetail/
    │   ├── QuickAdd/    # command panel
    │   ├── Alerts/      # floating meeting alert panel
    │   ├── Availability/
    │   ├── Onboarding/  # permission states
    │   └── Settings/
    ├── Support/         # FloatingPanel (NSPanel subclass), extensions
    └── Resources/       # Assets.xcassets, Info.plist, Nudgely.entitlements
```

### Rules
- **All business logic lives in `NudgelyCore`**, works on plain value types and is unit tested. The app layer maps `EKEvent` → `CalendarEvent`.
- `CalendarService` is a protocol so views can run against `MockCalendarService` in SwiftUI previews.
- Use **one** shared `EKEventStore` for the whole app.
- Refresh data on `EKEventStoreChanged`, `NSWorkspace.didWakeNotification`, and whenever the popover opens.
- "Now" is always injected (`now: Date`, `calendar: Calendar`) into Core functions, never read inside them, so tests are deterministic.

### Core models (value types, `Sendable`, `Equatable`)
```swift
struct CalendarEvent: Identifiable, Hashable {
    let id: String            // calendarItemExternalIdentifier + start timestamp (unique per occurrence)
    let eventIdentifier: String
    var title: String
    var start: Date
    var end: Date
    var isAllDay: Bool
    var calendarID: String
    var calendarColorHex: String
    var location: String?
    var notes: String?
    var url: URL?
    var myStatus: AttendanceStatus   // .accepted, .tentative, .declined, .pending, .notInvited (organizer/solo)
    var hasAttendees: Bool
}
struct ReminderItem: Identifiable, Hashable { id, title, due: Date?, isCompleted, listID, listColorHex }
struct CalendarInfo: Identifiable, Hashable { id, title, colorHex, sourceTitle, allowsModifications }
struct TimeSlot: Hashable { start: Date, end: Date }
enum MeetingService { case zoom, googleMeet, teams, webex, other(host: String) }
struct MeetingLink: Hashable { service: MeetingService, url: URL }
```

---

## 5. MVP features and acceptance criteria

### F0: App shell
- Menu bar icon. Clicking it opens a popover window about 360 pt wide and up to 600 pt tall.
- No Dock icon. A Quit item sits in the popover footer.
- **Done when:** the app builds, the icon appears and the popover opens and closes.

### F1: Calendar access and onboarding
- Permission states: `notDetermined` (explain why, with a "Grant access" button), `denied`/`restricted` (explain, plus an "Open System Settings" button that deep-links to Privacy → Calendars), and `fullAccess` (main UI).
- On macOS 14+ use `requestFullAccessToEvents()` / `requestFullAccessToReminders()`.
- If the user has no calendars, show an empty state explaining how to add accounts in System Settings → Internet Accounts.
- **Done when:** a fresh install prompts once, denying shows the recovery screen, and granting shows events without a relaunch.

### F2: Glance (popover)
- **Header:** today's date, a count of remaining events today, and a settings gear.
- **Month grid:** month/year label, prev/next arrows, click the label to return to today. Days with events show small dots in calendar colors (max 3). Today is highlighted. Clicking a day scrolls the agenda to it. Arrow keys move the selected day.
- **Agenda:** grouped by day (Today, Tomorrow, then weekday names) for the next 14 days. Each row shows a calendar color bar, time range (or "All day"), title, a relative badge ("in 25m", "now"), and a Join button if it has a meeting link. Past events today are dimmed. Declined events are hidden by default.
- **Event detail** (click a row): title, time, calendar, location (click to copy), notes with links you can click, a list of detected links, and actions: Join, Copy meeting link, Open in Calendar, Delete (with confirmation).
- **Footer:** Quick add button, Settings, Quit.
- **Done when:** events from every enabled calendar show up and stay correct after creating or deleting an event in Calendar.app.

### F3: Menu bar label
- Format options (setting): `icon only`, `icon + next event`, `icon + next event + countdown`.
- The next event is the next timed, non-declined event starting within 12 h (setting). If an event is in progress, show "now: <title>, 12m left".
- Titles are truncated to 20 characters (setting).
- Countdown formats come from `CountdownFormatter`: `45m`, `1h 20m`, `now`.
- Updates every 30 s, lined up to minute boundaries for the countdown.
- **Done when:** the label changes on the right minute, including across midnight and DST (unit tested in Core).

### F4: Meeting links and join
- `MeetingLinkDetector` scans `url`, `location` and `notes` (in that order) and returns the first conferencing link plus all other links.
- It must detect:
  - `zoom.us/j/…`, `*.zoom.us/j/…`, `zoom.us/my/…`, `zoommtg://`
  - `meet.google.com/abc-defg-hij`
  - `teams.microsoft.com/l/meetup-join/…`, `teams.live.com/meet/…`
  - `*.webex.com/…/j.php?…`, `*.webex.com/meet/…`
  - Extra domains the user adds in Settings
- Doc links (`docs.google.com`, `notion.so`, `figma.com`, `github.com`, other https) are returned as `secondaryLinks`.
- It must ignore Google Meet's "dial-in"/PIN noise and keep `?pwd=` query params on Zoom links.
- **Join** opens the URL with `NSWorkspace.shared.open`.
- Global shortcut (default ⌘⇧J, user can change it): join the current or next meeting starting within 10 min.
- **Done when:** a table of at least 20 real-world invite text fixtures passes in tests.

### F5: Meeting alerts
- `AlertScheduler` (Core, pure): takes `[CalendarEvent]`, `now` and settings, and returns `[ScheduledAlert(eventID, fireDate)]`.
  - Default lead time: 1 min before (setting: 0, 1, 2, 5, 10 min).
  - Only for timed events. Skip all-day, declined, and events on calendars the user disabled for alerts.
  - Option: "only events with a meeting link" (default ON).
  - Never re-fire an alert already shown or dismissed for that occurrence (track by `CalendarEvent.id`).
- The **floating alert panel** is a non-activating `NSPanel`, always on top, shown on all Spaces and over full-screen apps, in the top-right of the active screen. It shows the title, time and "starts in 1 min" (live), with buttons **Join** (primary), **Snooze 1m**, **Snooze 5m**, **Dismiss**. Esc dismisses it.
- It plays a gentle system sound (setting: on/off).
- Reschedule on data change, wake from sleep and settings changes.
- **Done when:** a test event created 2 minutes out triggers exactly one alert, snooze re-shows it, and dismiss doesn't.

### F6: Quick add
- Global shortcut (default ⌥Space, user can change it) opens a centered command panel. It's also reachable from the popover.
- A single text field with a live parsed preview shown as "pills": Title · Date · Time · Duration · Repeats · @Location · Calendar.
- `QuickAddParser` (Core) supports:
  - Dates: today, tomorrow, weekdays ("fri", "next tuesday"), "dec 24", "24/12" (follow locale), "in 3 days"
  - Times: "3pm", "15:00", "3:30pm", "noon", "midnight"
  - Ranges: "2-4pm", "14:00–15:30"
  - Durations: "for 45m", "for 1h", "for 1.5 hours" (default 30 min)
  - Recurrence: "every day", "every weekday", "every monday", "weekly", "monthly"
  - Location: "@Blue Bottle" (until the end, or the next keyword)
  - Calendar: "/work" picks a calendar by prefix match
  - Mode toggle: Tab switches **Event ↔ Reminder**
  - With no date or time, the event is today at the next half hour
- Enter saves to the selected calendar (default calendar set in Settings). Esc closes. After saving, show a short confirmation in the panel and close it.
- **Done when:** the parser passes at least 40 table-driven test cases, and events created this way show up correctly in Calendar.app.

### F7: Reminders
- Opt-in in Settings, which requests reminders access at that point.
- The agenda's Today section shows incomplete reminders due today or overdue (overdue in red), mixed in by time. Undated reminders appear in an "Anytime" section that collapses.
- A checkbox completes a reminder, with an undo toast for 5 s.
- Quick add in Reminder mode creates an `EKReminder` in the default list.
- You choose which lists to show in Settings.
- **Done when:** checking one off in Nudgely shows it completed in Reminders.app.

### F8: Availability ✨ (differentiator)
- `AvailabilityFinder` (Core): given events, a date range, working hours (default 09:00–17:00 Mon–Fri), minimum slot length (default 30 min) and buffer (default 0), it returns free `TimeSlot`s. Tentative events count as busy (setting). All-day events don't block time (setting).
- An **Availability panel** in the popover (button in the header) offers:
  - A range picker: Today / Next 3 days / This week / Next week
  - A list of free slots, each with a **Block** button (see F9)
  - **Copy availability**, which puts text like this on the clipboard:
    ```
    I'm free:
    • Tue, Dec 17: 10:00–11:30, 14:00–16:00
    • Wed, Dec 18: 09:00–10:00
    (times in GMT+3, Istanbul)
    ```
  - Optional second time zone: "Also show in: [time zone picker]", which adds a converted line per slot.
- `AvailabilityFormatter` (Core) handles the formatting, respects 12/24 h locale, and is tested.
- **Done when:** the copied text is correct for days with overlapping events, back-to-back events and events that cross the edges of working hours (tests).

### F9: Block time ✨ (differentiator)
- **Block** on a free slot opens a small sheet with a title (default "Focus"), and start and end set to the slot (adjustable), then creates the event on a chosen "focus calendar" (setting).
- From a reminder row: right-click → "Block time for this…" finds the next free slot at least 30 min long today (or tomorrow) and creates "Focus: <reminder title>" with the reminder's title in the notes.
- **Day health** line under the header (Core `DayHealth`), e.g. `5 meetings · 3h 20m free · ⚠︎ 3 back-to-back`. Back-to-back means a gap under 5 min between meetings.
- **Done when:** blocking creates the event, the agenda and free slots update immediately, and the day health line is correct (tests).

### F10: Settings window
Tabs:
- **General:** launch at login (`SMAppService.mainApp`), menu bar format, week starts on, 24 h override
- **Calendars:** show/hide per calendar, default calendar, focus calendar
- **Alerts:** on/off, lead time, links-only, sound, calendars excluded from alerts
- **Availability:** working hours and days, minimum slot, buffer, secondary time zone
- **Shortcuts:** KeyboardShortcuts recorders
- **Reminders:** enable, which lists, default list
- **About:** version

All settings live in `SettingsStore` (UserDefaults, `@Observable`).

### F11: Command bar (replaces the quick add panel)
- **Opening it:** the same global shortcut (default ⌥Space), the popover's search button (⌘F), or the footer's **New** button. It's a centered 580×440 panel.
- **One text field, results below it.** ↑/↓ moves the selection, Return runs the selected row, Tab switches Event ↔ Reminder, and Esc steps back (edit → detail → closed). Clicking a row runs it, and hovering over a row selects it.
- **Nothing typed:** the next meeting, then every action.
- **"time in Tokyo"**, "what time is it in NYC", "london time": a world clock row (`WorldTime`) showing the time there and how far ahead or behind it is. Return copies it. City aliases and zone abbreviations both work. A plain city name with no "time" is a search.
- **Text with a date or time** ("Lunch tomorrow 12pm"): **Create** comes first, with the quick-add pills (F6), then any matching actions and events.
- **Other text** ("planning"): matching actions (word prefixes, `CommandMatcher`), then matching events (`EventSearch`), with Create last.
- **Actions:**
  - Join next meeting
  - Copy today's agenda (`AgendaText`)
  - Copy my availability this week
  - Block 30 min of focus time (the next free gap, saved right away)
  - New reminder
  - Use 12- or 24-hour time
  - Open Calendar app
  - Open Settings
  - Quit
- **Choosing an event** opens its detail inside the panel, with Join, Copy link, Edit, Open in Calendar and Delete.
- **Done when:** Core tests cover search ranking, world time and command matching. App tests cover row order, actions, the search pool and hidden calendars.

### F12: Search
- `EventSearch`: every typed word must appear in the title, location or notes. Case, accents and the Turkish "ı" are ignored.
- **Order:** title matches first, then upcoming events (soonest first), then past events (most recent first). At most 6 results are shown.
- **Range:** a year either side of today, loaded when the command bar opens. Hidden calendars are never searched.

### F13: Edit events
- An **Edit** button (⌘E) appears in event detail, both in the popover and in the command bar, on calendars you can change.
- **Fields:** title, all-day, start, end (moving the start keeps the length), calendar, location and notes.
- **Repeating events** ask "Change only this event" or "Change this and future events".
- **Guests:** a note explains that guests get the change from the calendar provider. Adding or removing guests still happens in Calendar.app (an EventKit limit).
- **Validation:** an empty title gives "Add a title." An end before the start gives "The end must be after the start."
- **Done when:** app tests cover saving, trimming, moving to another calendar, and both validation errors.

### F14: Focus sessions (flexible Pomodoro)
- **Starting one:**
  - From the command bar: "focus", "focus 25", "focus for 1h", "just 5", "focus until 3pm", "focus until standup", or the Start / Just 5 actions.
  - From the Next up card ("Focus until 10:55"), a free-gap row, Now / Next mode, or a reminder's right-click menu ("Focus on this now").
- `FocusPlanner`:
  - The default length is 25 min (a setting).
  - It always ends `focusBufferMinutes` (default 5) before the next non-declined meeting, and says which meeting.
  - It refuses if less than 5 minutes fit.
- **While it runs:**
  - The menu bar shows a time disc and "Focus 18m".
  - The Next up card becomes a purple focus card with a live mm:ss countdown, a progress bar, +5 min and Stop.
- **Time's up:** a corner panel offers "Keep going +10", "5 min break" or "Stop". Nothing is forced. Breaks are teal, with their own countdown, then "Focus again" or "Done".
- **Sessions survive a relaunch.** A session that ended 30+ minutes ago is cleared.
- **Optional:**
  - Write sessions to the focus calendar (off by default). Extending moves the event's end; stopping early trims it, or deletes it within the first minute.
  - Run a user-named Shortcut on start and on stop, e.g. to turn macOS Focus on and off.

### F15: Transition nudges
- **15 min before:** the menu bar shows "Standup in 14m", even in icon-only mode (setting).
- **5 min before:** a quiet "Wrap up · Standup in 5 min" panel. While focusing it adds "Write one line about where you stopped". It closes itself after 90 s, or when the meeting alert appears.
- **Travel time** per series, set in event detail. Those meetings get "Leave in 5 min" and "Time to leave" instead of wrap-up.
- `NudgeScheduler` keeps each nudge only while it's still useful, and records shown nudges in `HandledAlertLog`.
- **Options:** nudge sound (off by default). A full-screen alert at meeting time (off by default) covers the screen above full-screen apps: Return joins, 1/5 snooze, Esc dismisses.

### F16: Visual time
- **Menu bar icon:** a "Today's date" or "Time disc" setting. The disc empties over the hour before the next meeting, and always shows the time left during focus.
- **Next up card:** a time-left bar.
- **Today's agenda:** "1h 30m free · Focus" rows for gaps of 15+ minutes (`FreeGaps`).

### F17: Now / Next mode
- Toggled from the header (◐), Settings → Focus, or the command bar.
- **It shows only:** the Next up card (now, or a focus session or break), or "Nothing right now · 38 min until Standup · Focus"; the next meeting; and **One thing**, a single pinned reminder you can complete or focus on.
- Pin from the menu in Now / Next mode, or by right-clicking a reminder.
- "Show the full day" switches back.

### Out of scope for the MVP (don't build)
Direct Google or Microsoft APIs, RSVP, invitees, iOS app, widgets, AI/LLM features, camera preview, world clock panel (the command bar's "time in …" covers one-off lookups), notes, sync, accounts, analytics, licensing/payments, auto-updates (Sparkle comes post-MVP).

---

## 6. Non-functional requirements
- **Performance:** the popover opens in under 150 ms with 500 events in the 14-day window. Fetch on a background task, publish on the main actor. Memory use under 80 MB when idle.
- **Battery:** no busy polling. One timer for the menu bar label (30 s), one-shot timers for alerts.
- **Correctness:** time zones, DST, midnight rollover, locale date formats, the first weekday from `Calendar.current`.
- **Accessibility:** every control has an accessibility label. Full keyboard navigation in the popover and the quick add panel. Respect Reduce Motion and Increase Contrast.
- **Privacy:** no network calls at all. Any future network code needs explicit approval.
- **Light and dark mode** both look right.

---

## 7. Visual language (original, native-first)
- Native macOS materials: `.regularMaterial` popover background, SF Pro / SF Mono for times, the system accent color.
- 10 pt corner radius on cards, 6 pt on buttons, 8 pt grid spacing, 12 pt horizontal padding.
- Calendar colors appear only as a 3 pt left bar on rows and dots on the month grid. Everything else is neutral.
- Times are right-aligned in monospaced digits (`.monospacedDigit()`).
- One primary action per surface (Join, Save, Copy), using `.borderedProminent`.
- Subtle motion only (0.15 s ease), and none with Reduce Motion on.
- Menu bar icon: an SF Symbol to start (e.g. `calendar.badge.clock`). A custom template icon comes later.

---

## 8. MVP milestones
| Phase | Delivers |
|---|---|
| 0 | Project bootstrap, F0 |
| 1 | F1, data layer, mock service |
| 2 | F2, F3 |
| 3 | F4, F5 |
| 4 | F6 |
| 5 | F7 |
| 6 | F8, F9 |
| 7 | F10, polish, accessibility, performance, release build |
