import AppKit
import Foundation
import KeyboardShortcuts
import NudgelyCore
import Observation

struct SlotDay: Identifiable, Equatable {
    var day: Date
    var title: String
    var slots: [TimeSlot]
    var id: Date { day }
}

struct BlockDraft: Identifiable, Equatable {
    var id = UUID()
    var title: String
    var start: Date
    var end: Date
    var notes: String?
}

@MainActor
@Observable
final class AppModel {
    let service: any CalendarService
    let settings: SettingsStore
    let alerts: AlertController
    let quickAdd: QuickAddController

    var eventAccess: CalendarAccess = .notDetermined
    var reminderAccess: CalendarAccess = .notDetermined
    var events: [CalendarEvent] = []
    var reminders: [ReminderItem] = []
    var calendars: [CalendarInfo] = []
    var reminderLists: [CalendarInfo] = []
    /// The current time. Real time in the app; tests pass a fixed date so they behave the same
    /// at any hour, on any weekday.
    @ObservationIgnored let clock: () -> Date
    var now: Date
    var displayedMonth: Date
    var selectedDay: Date
    var detail: CalendarEvent?
    // Command bar state. The typed text is `quickAddText`.
    var commandSelection = 0
    var commandDetail: CalendarEvent?
    var commandEditing: CalendarEvent?
    var commandMessage: String?
    /// A year either side of today, loaded when the command bar opens so search reaches past the agenda.
    var searchPool: [CalendarEvent] = []
    /// The event being edited in the popover.
    var editing: CalendarEvent?
    var editError: String?
    var showingAvailability = false
    var availabilityRange: AvailabilityRange = .today
    var blockDraft: BlockDraft?
    var blockError: String?
    var undoReminder: ReminderItem?
    var statusMessage: String?
    var copiedAvailability = false
    var quickAddText = ""
    var quickAddMode: QuickAddMode = .event
    var quickAddError: String?
    var quickAddSaved = false
    private var isSavingQuickAdd = false
    var agenda = Agenda(days: [])
    var month = MonthGridModel(title: "", days: [])
    var health = DayHealth(meetingCount: 0, freeTime: 0, backToBackCount: 0)
    var menuBar = MenuBarContent(text: nil, accessibilityLabel: "Nudgely")
    var remainingText = ""
    /// Today's next or current meeting, shown in the "Next up" card.
    var nextUp: CalendarEvent?
    /// Occurrence ids of meetings that clash with another meeting.
    var overlapIDs: Set<String> = []
    /// The running focus session or break, if any.
    var focus: FocusSession?
    /// Free stretches left today, for "38 min free · Focus" rows.
    var todayGaps: [TimeSlot] = []
    @ObservationIgnored var focusTask: Task<Void, Never>?
    @ObservationIgnored let storage: UserDefaults
    /// Detected links per event, rebuilt with the derived state, so rows don't re-scan notes on every redraw.
    @ObservationIgnored private var linkCache: [String: DetectedMeetingLinks] = [:]

    private var tickTimer: Timer?
    private var reloadGeneration = 0
    private var loaded: [DateInterval] = []
    private var copiedTask: Task<Void, Never>?

    init(
        service: (any CalendarService)? = nil,
        registerShortcuts: Bool = true,
        defaults: UserDefaults = .standard,
        clock: @escaping () -> Date = Date.init
    ) {
        let resolved = service ?? Self.defaultService()
        let start = clock()
        self.clock = clock
        self.now = start
        self.service = resolved
        let settings = SettingsStore(defaults: defaults)
        self.settings = settings
        self.alerts = AlertController(defaults: defaults)
        self.quickAdd = QuickAddController()
        self.storage = defaults
        let today = settings.makeCalendar().startOfDay(for: start)
        displayedMonth = today
        selectedDay = today
        alerts.model = self
        quickAdd.model = self
        serviceChange()
        settings.onChange = { [weak self] in
            self?.refreshDerived()
            self?.alerts.reschedule()
        }
        if registerShortcuts {
            KeyboardShortcuts.onKeyUp(for: .joinNextMeeting) { [weak self] in
                Task { @MainActor in self?.joinNext() }
            }
            KeyboardShortcuts.onKeyUp(for: .quickAdd) { [weak self] in
                Task { @MainActor in self?.quickAdd.toggle() }
            }
        }
        armClock()
        restoreFocus()
        Task { await reload() }
    }

    /// Events on visible calendars, one per occurrence. When an invite is on two visible
    /// calendars, the first copy is shown.
    var shownEvents: [CalendarEvent] {
        var seen: Set<String> = []
        return events.filter { event in
            !settings.hiddenCalendarIDs.contains(event.calendarID) && seen.insert(event.id).inserted
        }
    }

    var allCalendarsHidden: Bool {
        !calendars.isEmpty && calendars.allSatisfy { settings.hiddenCalendarIDs.contains($0.id) }
    }

    func reload() async {
        // A newer reload supersedes this one, so a slow fetch can't overwrite fresher data.
        reloadGeneration += 1
        let generation = reloadGeneration
        advanceClock()
        service.refreshAccess()
        eventAccess = service.eventAccess
        reminderAccess = service.reminderAccess
        guard service.eventAccess == .fullAccess else {
            events = []
            calendars = []
            loaded = []
            refreshDerived()
            return
        }
        let windows = fetchWindows()
        var fetched: [CalendarEvent] = []
        var seen: Set<String> = []
        for window in windows {
            let batch = await service.events(in: window)
            // Fetch windows overlap, so the same occurrence can arrive twice. Keep one per calendar:
            // the same invite on two calendars is two copies, and either may be hidden.
            for event in batch where seen.insert("\(event.calendarID)\u{1F}\(event.id)").inserted {
                fetched.append(event)
            }
        }
        guard generation == reloadGeneration else { return }
        events = fetched
        loaded = windows
        calendars = service.calendars().sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        if settings.remindersEnabled, service.reminderAccess == .fullAccess {
            let items = await service.reminders()
            guard generation == reloadGeneration else { return }
            reminders = items
            reminderLists = service.reminderLists()
        } else {
            reminders = []
            if service.reminderAccess == .fullAccess {
                reminderLists = service.reminderLists()
            }
        }
        refreshDerived()
        alerts.reschedule()
    }

    func refreshDerived() {
        let shown = shownEvents
        agenda = AgendaBuilder.build(
            events: shown,
            reminders: settings.remindersEnabled ? reminders : [],
            now: now,
            calendar: calendar,
            includeDeclined: settings.includeDeclined,
            visibleReminderListIDs: settings.visibleReminderListIDs,
            alwaysInclude: selectedDay
        )
        month = MonthGrid.make(month: displayedMonth, events: shown, now: now, calendar: calendar)
        health = DayHealthCalculator.evaluate(events: shown, day: now, hours: settings.workingHours(), calendar: calendar)
        menuBar = MenuBarContentMaker.make(
            events: shown,
            now: now,
            calendar: calendar,
            style: settings.menuBarStyle,
            withinHours: settings.withinHours,
            titleLimit: settings.titleLimit
        )
        let today = calendar.startOfDay(for: now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        linkCache = [:]
        overlapIDs = EventOverlaps.ids(in: shown)
        todayGaps = FreeGaps.today(events: shown, now: now, calendar: calendar)
        nextUp = NextEventSelector.next(in: shown, now: now, withinHours: 24, calendar: calendar)
            .flatMap { $0.start < tomorrow ? $0 : nil }
        let remaining = shown.filter { event in
            !event.isAllDay && event.myStatus != .declined && event.end > now && event.start < tomorrow && event.end > today
        }.count
        remainingText = remaining == 1 ? "1 left today" : "\(remaining) left today"
    }

    var calendar: Calendar { settings.makeCalendar() }

    func grantEventAccess() async {
        _ = await service.requestEventAccess()
        await reload()
    }

    func enableReminders(_ enabled: Bool) async {
        if enabled {
            let granted = await service.requestReminderAccess()
            settings.remindersEnabled = granted
        } else {
            settings.remindersEnabled = false
        }
        await reload()
    }

    func openSettings() {
        SettingsPresenter.shared.show(model: self)
    }

    func quit() {
        NSApplication.shared.terminate(nil)
    }

    func select(day: Date) {
        selectedDay = calendar.startOfDay(for: day)
        displayedMonth = selectedDay
        refreshDerived()
        loadMonthIfNeeded()
    }

    func shiftMonth(by value: Int) {
        displayedMonth = calendar.date(byAdding: .month, value: value, to: displayedMonth) ?? displayedMonth
        refreshDerived()
        loadMonthIfNeeded()
    }

    func showToday() {
        selectedDay = calendar.startOfDay(for: now)
        displayedMonth = selectedDay
        refreshDerived()
        loadMonthIfNeeded()
    }

    func join(_ event: CalendarEvent) {
        let links = links(for: event)
        guard let url = links.primary?.url else { return }
        NSWorkspace.shared.open(url)
    }

    func joinNext() {
        if let event = NextEventSelector.joinCandidate(
            in: shownEvents,
            now: now,
            extraDomains: settings.extraMeetingDomains
        ) {
            join(event)
        } else {
            alerts.showNoMeeting()
        }
    }

    /// Saves an edit and returns the event as it is now, or nil (with `editError` set) when it failed.
    func saveEdit(_ original: CalendarEvent, edit: EventEdit, futureEvents: Bool) async -> CalendarEvent? {
        var edit = edit
        edit.title = edit.title.trimmingCharacters(in: .whitespacesAndNewlines)
        edit.location = edit.location?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        edit.notes = edit.notes?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        guard !edit.title.isEmpty else {
            editError = "Add a title."
            return nil
        }
        guard edit.isAllDay || edit.end > edit.start else {
            editError = "The end must be after the start."
            return nil
        }
        do {
            let newID = try service.updateEvent(
                id: original.id,
                calendarID: original.calendarID,
                edit: edit,
                futureEvents: futureEvents
            )
            editError = nil
            await reload()
            return events.first { $0.id == newID && $0.calendarID == edit.calendarID }
                ?? events.first { $0.id == newID }
                ?? original
        } catch {
            editError = error.localizedDescription
            return nil
        }
    }

    func delete(_ event: CalendarEvent) async {
        do {
            try service.deleteEvent(id: event.id, calendarID: event.calendarID)
            detail = nil
            await reload()
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    func links(for event: CalendarEvent) -> DetectedMeetingLinks {
        let key = "\(event.calendarID)\u{1F}\(event.id)"
        if let cached = linkCache[key] { return cached }
        let detected = MeetingLinkDetector.detect(
            url: event.url,
            location: event.location,
            notes: event.notes,
            extraDomains: settings.extraMeetingDomains
        )
        linkCache[key] = detected
        return detected
    }

    func toggle(_ reminder: ReminderItem) async {
        do {
            try service.completeReminder(id: reminder.id, completed: !reminder.isCompleted)
            if !reminder.isCompleted {
                undoReminder = reminder
                let id = reminder.id
                Task { [weak self] in
                    try? await Task.sleep(nanoseconds: 5_000_000_000)
                    if self?.undoReminder?.id == id { self?.undoReminder = nil }
                }
            }
            await reload()
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func undoComplete() async {
        guard let reminder = undoReminder else { return }
        undoReminder = nil
        try? service.completeReminder(id: reminder.id, completed: false)
        await reload()
    }

    /// Free slots grouped by day, with a heading for each day ("Today", "Tomorrow", "Monday, December 21").
    func slotsByDay() -> [SlotDay] {
        let calendar = calendar
        let grouped = Dictionary(grouping: slots()) { calendar.startOfDay(for: $0.start) }
        let today = calendar.startOfDay(for: now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        return grouped.keys.sorted().map { day in
            let title: String
            if day == today {
                title = "Today"
            } else if day == tomorrow {
                title = "Tomorrow"
            } else {
                title = dayTitle(day)
            }
            return SlotDay(day: day, title: title, slots: (grouped[day] ?? []).sorted { $0.start < $1.start })
        }
    }

    func slots() -> [TimeSlot] {
        let interval = availabilityInterval()
        return AvailabilityFinder.freeSlots(
            events: shownEvents,
            from: interval.start,
            through: interval.end,
            now: now,
            hours: settings.workingHours(),
            calendar: calendar
        )
    }

    /// Exactly the text "Copy availability" puts on the clipboard.
    func availabilityText() -> String {
        AvailabilityFormatter.format(
            slots: slots(),
            timeZone: calendar.timeZone,
            secondaryTimeZone: settings.secondaryTimeZoneID.flatMap(TimeZone.init(identifier:)),
            calendar: calendar,
            use24Hour: settings.use24Hour(for: calendar)
        )
    }

    /// The working hours on a given day, for drawing the busy/free bar.
    func workWindow(on day: Date) -> DateInterval? {
        let start = calendar.date(byAdding: .minute, value: settings.workStartMinutes, to: calendar.startOfDay(for: day))
        let end = calendar.date(byAdding: .minute, value: settings.workEndMinutes, to: calendar.startOfDay(for: day))
        guard let start, let end, end > start else { return nil }
        return DateInterval(start: start, end: end)
    }

    func copyAvailability() {
        copy(availabilityText())
        copiedAvailability = true
        copiedTask?.cancel()
        copiedTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            self?.copiedAvailability = false
        }
    }

    func beginBlock(_ slot: TimeSlot) {
        blockError = nil
        blockDraft = BlockDraft(title: "Focus", start: slot.start, end: slot.end, notes: nil)
    }

    func beginBlock(reminder: ReminderItem) {
        guard let slot = AvailabilityFinder.nextBlock(
            events: shownEvents,
            duration: 30 * 60,
            now: now,
            hours: settings.workingHours(),
            calendar: calendar
        ) else {
            statusMessage = "No 30 minute gap today or tomorrow."
            return
        }
        let end = min(slot.end, slot.start.addingTimeInterval(30 * 60))
        blockError = nil
        blockDraft = BlockDraft(title: "Focus: \(reminder.title)", start: slot.start, end: end, notes: reminder.title)
    }

    func saveBlock() async {
        guard let draft = blockDraft else { return }
        do {
            try service.createEvent(NewEventDraft(
                title: draft.title.isEmpty ? "Focus" : draft.title,
                start: draft.start,
                end: draft.end,
                isAllDay: false,
                calendarID: settings.focusCalendarID ?? settings.defaultCalendarID,
                location: nil,
                notes: draft.notes,
                recurrence: nil
            ))
            blockDraft = nil
            await reload()
        } catch {
            blockError = error.localizedDescription
        }
    }

    func saveQuickAdd() async {
        // Enter pressed twice, or Enter then Save, must not create the event twice.
        guard !isSavingQuickAdd, !quickAddSaved else { return }
        isSavingQuickAdd = true
        defer { isSavingQuickAdd = false }
        let parsed = QuickAddParser.parse(quickAddText, now: now, calendar: calendar, mode: quickAddMode)
        guard !parsed.title.isEmpty else {
            quickAddError = "Add a title."
            return
        }
        do {
            if quickAddMode == .reminder {
                if service.reminderAccess != .fullAccess {
                    let granted = await service.requestReminderAccess()
                    settings.remindersEnabled = granted
                    guard granted else {
                        quickAddError = "Reminders access is off."
                        return
                    }
                }
                try service.createReminder(NewReminderDraft(
                    title: parsed.title,
                    due: parsed.start,
                    timeSpecified: parsed.specifiesTime,
                    listID: settings.defaultReminderListID
                ))
            } else {
                guard let start = parsed.start, let end = parsed.end else {
                    quickAddError = "Add a time."
                    return
                }
                let calendarID = hintedCalendarID(parsed.calendarHint) ?? settings.defaultCalendarID
                try service.createEvent(NewEventDraft(
                    title: parsed.title,
                    start: start,
                    end: end,
                    isAllDay: parsed.isAllDay,
                    calendarID: calendarID,
                    location: parsed.location,
                    notes: nil,
                    recurrence: parsed.recurrence
                ))
            }
            quickAddError = nil
            quickAddSaved = true
            try? await Task.sleep(nanoseconds: 600_000_000)
            quickAdd.close()
            quickAddText = ""
            quickAddSaved = false
            await reload()
        } catch {
            quickAddError = error.localizedDescription
        }
    }

    /// "in 16m", "12m left", "now", "Ended" or "All day".
    func badge(for event: CalendarEvent) -> String {
        if event.isAllDay { return "All day" }
        if event.end <= now { return "Ended" }
        if event.start <= now { return CountdownFormatter.remaining(from: now, to: event.end) }
        let upcoming = CountdownFormatter.upcoming(from: now, to: event.start)
        return upcoming == "now" ? "now" : "in \(upcoming)"
    }

    /// False for read-only calendars (subscribed, holidays, some shared ones).
    func canModify(_ event: CalendarEvent) -> Bool {
        calendars.first { $0.id == event.calendarID }?.allowsModifications ?? true
    }

    func clockString(_ date: Date) -> String {
        ClockFormat.string(date, calendar: calendar, use24Hour: settings.use24Hour(for: calendar))
    }

    func dayTitle(_ date: Date) -> String {
        var style = Date.FormatStyle().weekday(.wide).month(.wide).day()
        style.locale = calendar.locale ?? .current
        style.timeZone = calendar.timeZone
        return date.formatted(style)
    }

    /// Where quick add will save: the "/work" calendar if one matches, else the default calendar or list.
    func quickAddDestination(hint: String?) -> CalendarInfo? {
        if quickAddMode == .reminder {
            let id = settings.defaultReminderListID
            return reminderLists.first { $0.id == id } ?? reminderLists.first
        }
        let id = hintedCalendarID(hint) ?? settings.defaultCalendarID ?? service.defaultEventCalendarID()
        return calendars.first { $0.id == id } ?? calendars.first { $0.allowsModifications }
    }

    private func hintedCalendarID(_ hint: String?) -> String? {
        guard let hint, !hint.isEmpty else { return nil }
        let needle = hint.lowercased()
        return calendars.first { $0.allowsModifications && $0.title.lowercased().hasPrefix(needle) }?.id
    }

    private func availabilityInterval() -> DateInterval {
        let today = calendar.startOfDay(for: now)
        switch availabilityRange {
        case .today:
            let end = calendar.date(byAdding: .day, value: 1, to: today) ?? today
            return DateInterval(start: now, end: end)
        case .next3:
            let end = calendar.date(byAdding: .day, value: 3, to: today) ?? today
            return DateInterval(start: now, end: end)
        case .thisWeek:
            let start = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
            let end = calendar.date(byAdding: .day, value: 7, to: start) ?? today
            return DateInterval(start: max(now, start), end: end)
        case .nextWeek:
            let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
            let start = calendar.date(byAdding: .day, value: 7, to: thisWeek) ?? today
            let end = calendar.date(byAdding: .day, value: 7, to: start) ?? start
            return DateInterval(start: start, end: end)
        }
    }

    private func serviceChange() {
        service.changeHandler = { [weak self] in
            Task { await self?.reload() }
        }
    }

    /// The agenda window (yesterday through the next 16 days) plus the weeks the month grid is showing.
    private func fetchWindows() -> [DateInterval] {
        let start = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: now)) ?? now
        let end = calendar.date(byAdding: .day, value: 17, to: start) ?? start
        let base = DateInterval(start: start, end: max(start, end))
        let month = monthWindow()
        if base.start <= month.start && month.end <= base.end { return [base] }
        return [base, month]
    }

    private func monthWindow() -> DateInterval {
        let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: displayedMonth)) ?? displayedMonth
        let start = calendar.date(byAdding: .day, value: -7, to: monthStart) ?? monthStart
        let end = calendar.date(byAdding: .day, value: 43, to: monthStart) ?? monthStart
        return DateInterval(start: start, end: max(start, end))
    }

    private func loadMonthIfNeeded() {
        guard eventAccess == .fullAccess else { return }
        let month = monthWindow()
        guard !loaded.contains(where: { $0.start <= month.start && month.end <= $0.end }) else { return }
        Task { await reload() }
    }

    /// Moves `now` forward. When the day rolled over, a selection that was on "today" follows it.
    @discardableResult
    private func advanceClock() -> Bool {
        let previous = now
        now = clock()
        guard !calendar.isDate(previous, inSameDayAs: now) else { return false }
        if calendar.isDate(selectedDay, inSameDayAs: previous) {
            selectedDay = calendar.startOfDay(for: now)
            displayedMonth = selectedDay
        }
        return true
    }

    private func tick() {
        let dayChanged = advanceClock()
        refreshDerived()
        if dayChanged {
            Task { await reload() }
        }
        armClock()
    }

    private func armClock() {
        tickTimer?.invalidate()
        let fire = MenuBarClock.nextFire(after: clock(), calendar: calendar)
        let timer = Timer(fire: fire, interval: 0, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer
    }

    private static func defaultService() -> any CalendarService {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--mock-stress") {
            return MockCalendarService(stressCount: 500)
        }
        if arguments.contains("--mock") {
            return MockCalendarService()
        }
        return EventKitCalendarService()
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
