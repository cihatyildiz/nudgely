import AppKit
import NudgelyCore

/// One line in the command bar's results.
enum CommandRow: Identifiable, Equatable {
    /// Save what's typed as an event or reminder.
    case create
    /// "focus", "focus 25", "just 5", "focus until standup".
    case focus(FocusRequest)
    case worldTime(WorldTimeMatch)
    case action(CommandAction)
    case event(CalendarEvent)

    var id: String {
        switch self {
        case .create: return "create"
        case .focus: return "focus"
        case .worldTime(let match): return "time:\(match.timeZone.identifier)"
        case .action(let action): return "action:\(action.id)"
        case .event(let event): return "event:\(event.calendarID):\(event.id)"
        }
    }
}

struct CommandAction: Identifiable, Equatable {
    var id: String
    var title: String
    var symbol: String
    var keywords: [String] = []
}

extension AppModel {
    var commandActions: [CommandAction] {
        var focusActions: [CommandAction] = []
        if let focus, focus.kind == .focus {
            focusActions.append(CommandAction(id: "stopFocus", title: "Stop focus session", symbol: "stop.circle", keywords: ["end", "pomodoro", "timer"]))
        } else {
            focusActions.append(CommandAction(id: "startFocus", title: "Start a \(settings.focusMinutes)-min focus session", symbol: "timer", keywords: ["pomodoro", "timer", "deep", "work", "concentrate"]))
            focusActions.append(CommandAction(id: "just5", title: "Just 5 minutes (easy start)", symbol: "tortoise", keywords: ["start", "focus", "timer", "stuck"]))
        }
        return focusActions + [
            CommandAction(id: "join", title: "Join next meeting", symbol: "video.fill", keywords: ["call", "zoom", "meet", "teams"]),
            CommandAction(id: "agenda", title: "Copy today's agenda", symbol: "doc.on.clipboard", keywords: ["schedule", "day"]),
            CommandAction(id: "availability", title: "Copy my availability this week", symbol: "calendar.badge.checkmark", keywords: ["free", "slots", "share"]),
            CommandAction(id: "focus", title: "Block 30 min of focus time", symbol: "brain.head.profile", keywords: ["deep", "work", "free"]),
            CommandAction(id: "reminder", title: "New reminder", symbol: "checklist", keywords: ["todo", "task"]),
            CommandAction(id: "timeFormat", title: uses24HourClock ? "Use 12-hour time" : "Use 24-hour time", symbol: "clock", keywords: ["format", "am", "pm", "clock"]),
            CommandAction(id: "calm", title: settings.calmMode ? "Show the full day" : "Now / Next mode (calm view)", symbol: "circle.lefthalf.filled", keywords: ["calm", "simple", "overwhelm", "minimal"]),
            CommandAction(id: "calendarApp", title: "Open Calendar app", symbol: "calendar", keywords: ["ical"]),
            CommandAction(id: "settings", title: "Open Settings", symbol: "gearshape", keywords: ["preferences", "options"]),
            CommandAction(id: "quit", title: "Quit Nudgely", symbol: "power", keywords: ["exit", "close"]),
        ]
    }

    /// The rows for what's typed, in the order shown.
    ///
    /// - Nothing typed: the next meeting, then every action.
    /// - "time in Tokyo": the world clock.
    /// - Text with a date or time ("Lunch tomorrow 12pm"): Create first, then matching actions and events.
    /// - Other text ("planning"): matching actions and events first, Create last.
    func commandRows() -> [CommandRow] {
        let query = quickAddText.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty {
            let next = nextUp.map { [CommandRow.event($0)] } ?? []
            return next + commandActions.map { .action($0) }
        }
        if let match = WorldTime.match(query) {
            return [.worldTime(match)]
        }
        if let request = FocusCommand.parse(query, now: now, calendar: calendar) {
            return [.focus(request)]
        }
        let actions = commandActions
            .filter { CommandMatcher.matches(query, title: $0.title, keywords: $0.keywords) }
            .prefix(3)
            .map { CommandRow.action($0) }
        let found = EventSearch.results(for: query, in: searchableEvents, now: now, limit: 6).map { CommandRow.event($0) }
        let parsed = QuickAddParser.parse(query, now: now, calendar: calendar, mode: quickAddMode)
        if parsed.specifiesDate || parsed.specifiesTime || quickAddMode == .reminder || (actions.isEmpty && found.isEmpty) {
            return [.create] + actions + found
        }
        return actions + found + [.create]
    }

    /// Searches the wide pool once it's loaded, else what the agenda already has. Hidden calendars stay hidden.
    private var searchableEvents: [CalendarEvent] {
        let pool = searchPool.isEmpty ? events : searchPool
        return pool.filter { !settings.hiddenCalendarIDs.contains($0.calendarID) }
    }

    func loadSearchPool() async {
        guard eventAccess == .fullAccess else { return }
        let start = calendar.date(byAdding: .year, value: -1, to: now) ?? now
        let end = calendar.date(byAdding: .year, value: 1, to: now) ?? now
        searchPool = await service.events(in: DateInterval(start: start, end: end))
    }

    func moveCommandSelection(_ step: Int) {
        let count = commandRows().count
        guard count > 0 else { return }
        commandSelection = min(max(0, commandSelection + step), count - 1)
    }

    /// Called whenever the text changes, so Enter always acts on the top row of fresh results.
    func resetCommandSelection() {
        commandSelection = 0
        commandMessage = nil
    }

    func performSelectedCommand() async {
        let rows = commandRows()
        guard rows.indices.contains(commandSelection) else { return }
        await perform(rows[commandSelection])
    }

    func perform(_ row: CommandRow) async {
        switch row {
        case .create:
            await saveQuickAdd()
        case .focus(let request):
            let result = planFocus(request)
            commandMessage = startFocus(request)
            if case .plan = result {
                quickAddText = ""
                quickAdd.close()
            }
        case .worldTime(let match):
            let there = WorldTime.describe(match, now: now, calendar: calendar, use24Hour: settings.use24Hour(for: calendar))
            copy("\(there.time) in \(match.place) (\(there.detail))")
            commandMessage = "Copied the time in \(match.place)"
        case .event(let event):
            commandDetail = event
        case .action(let action):
            await run(action)
        }
    }

    private func run(_ action: CommandAction) async {
        switch action.id {
        case "startFocus", "just5":
            let request: FocusRequest = action.id == "just5" ? .minutes(5) : .standard
            let result = planFocus(request)
            commandMessage = startFocus(request)
            if case .plan = result {
                quickAddText = ""
                quickAdd.close()
            }
        case "stopFocus":
            stopFocus()
            commandMessage = "Focus session stopped"
        case "calm":
            settings.calmMode.toggle()
            commandMessage = settings.calmMode ? "Now / Next mode is on" : "Showing the full day"
        case "join":
            if NextEventSelector.joinCandidate(in: shownEvents, now: now, extraDomains: settings.extraMeetingDomains) != nil {
                quickAdd.close()
            }
            joinNext()
        case "agenda":
            copy(AgendaText.format(day: now, events: shownEvents, calendar: calendar, use24Hour: settings.use24Hour(for: calendar)))
            commandMessage = "Today's agenda copied"
        case "availability":
            availabilityRange = .thisWeek
            copyAvailability()
            commandMessage = "This week's free times copied"
        case "focus":
            await blockNextFocusTime()
        case "reminder":
            quickAddMode = .reminder
            if CommandMatcher.matches(quickAddText, title: action.title, keywords: action.keywords) {
                quickAddText = ""
            }
            commandMessage = "Type the reminder, then press Return"
        case "timeFormat":
            settings.hourCycle = uses24HourClock ? .h12 : .h24
            commandMessage = uses24HourClock ? "Now showing 24-hour time" : "Now showing 12-hour time"
        case "calendarApp":
            quickAdd.close()
            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/Calendar.app"), configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
        case "settings":
            quickAdd.close()
            openSettings()
        case "quit":
            quit()
        default:
            break
        }
    }

    /// Puts a 30-minute "Focus" event in the next free gap today or tomorrow.
    func blockNextFocusTime() async {
        guard let slot = AvailabilityFinder.nextBlock(
            events: shownEvents,
            duration: 30 * 60,
            now: now,
            hours: settings.workingHours(),
            calendar: calendar
        ) else {
            commandMessage = "No 30-minute gap today or tomorrow"
            return
        }
        let end = min(slot.end, slot.start.addingTimeInterval(30 * 60))
        do {
            try service.createEvent(NewEventDraft(
                title: "Focus",
                start: slot.start,
                end: end,
                isAllDay: false,
                calendarID: settings.focusCalendarID ?? settings.defaultCalendarID,
                location: nil,
                notes: nil,
                recurrence: nil
            ))
            await reload()
            commandMessage = "Focus blocked \(clockString(slot.start))–\(clockString(end))"
        } catch {
            commandMessage = error.localizedDescription
        }
    }

    /// Whether times currently show as 24-hour, after the user's setting and the system default.
    var uses24HourClock: Bool {
        if let forced = settings.use24Hour(for: calendar) { return forced }
        let pattern = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: calendar.locale ?? .current) ?? ""
        return !pattern.contains("a")
    }

    func resetCommandBar() {
        commandSelection = 0
        commandDetail = nil
        commandEditing = nil
        commandMessage = nil
    }
}
