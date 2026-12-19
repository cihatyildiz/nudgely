import Foundation
import NudgelyCore
import Testing
@testable import Nudgely

@Suite(.serialized)
@MainActor
struct AppActivityTests {
    @Test func deniedAccessStaysOnTheEmptyStateUntilGranted() async {
        let harness = Harness(access: .denied)
        await harness.model.reload()
        #expect(harness.model.eventAccess == .denied)
        #expect(harness.model.events.isEmpty)

        let granted = await harness.model.service.requestEventAccess()
        #expect(granted)
        await harness.model.reload()
        #expect(harness.model.eventAccess == .fullAccess)
        #expect(harness.model.events.contains { $0.title == "Planning" })
    }

    @Test func agendaHidesDeclinedEventsUntilTheSettingChanges() async {
        let harness = Harness()
        await harness.model.reload()
        let today = harness.model.agenda.days[0]
        #expect(today.title == "Today")
        #expect(today.entries.contains { $0.id == "event:plan" })
        #expect(!today.entries.contains { $0.id == "event:lunch" })

        harness.model.settings.includeDeclined = true
        #expect(harness.model.agenda.days[0].entries.contains { $0.id == "event:lunch" })
    }

    @Test func hidingEveryCalendarClearsTheAgenda() async {
        let harness = Harness()
        await harness.model.reload()
        harness.model.settings.hiddenCalendarIDs = Set(harness.model.calendars.map(\.id))
        #expect(harness.model.allCalendarsHidden)
        #expect(harness.model.shownEvents.isEmpty)
        #expect(harness.model.menuBar.text == nil)
    }

    @Test func quickAddCreatesAnEventTheAgendaCanSee() async {
        let harness = Harness()
        await harness.model.reload()
        harness.model.quickAddText = "Deep work tomorrow 9am for 1h"
        harness.model.quickAddMode = .event
        await harness.model.saveQuickAdd()
        #expect(harness.model.events.contains { $0.title == "Deep work" })
        let tomorrow = harness.model.agenda.days.first { $0.heading == .tomorrow }
        #expect(tomorrow?.entries.contains { $0.id.hasPrefix("event:mock-") } == true)
    }

    @Test func blockingAFreeSlotAddsAFocusEvent() async throws {
        let harness = Harness()
        await harness.model.reload()
        harness.model.availabilityRange = .nextWeek
        let slot = try #require(harness.model.slots().first)
        harness.model.beginBlock(slot)
        await harness.model.saveBlock()
        #expect(harness.model.blockDraft == nil)
        #expect(harness.model.events.contains { $0.title == "Focus" && $0.calendarID == "focus" })
    }

    @Test func completingAReminderCanBeUndone() async throws {
        let harness = Harness()
        await harness.model.enableReminders(true)
        let milk = try #require(harness.model.reminders.first { $0.id == "milk" })
        await harness.model.toggle(milk)
        #expect(harness.model.undoReminder?.id == "milk")
        #expect(!harness.model.reminders.contains { $0.id == "milk" })
        await harness.model.undoComplete()
        #expect(harness.model.undoReminder == nil)
        #expect(harness.model.reminders.contains { $0.id == "milk" })
    }

    @Test func fiveHundredEventsRefreshInsideThePopoverBudget() async {
        let harness = Harness(stressCount: 500)
        await harness.model.reload()
        #expect(harness.model.events.count == 500)
        let start = ContinuousClock.now
        harness.model.refreshDerived()
        let elapsed = start.duration(to: .now)
        #expect(elapsed < .milliseconds(150))
        #expect(!harness.model.agenda.days.isEmpty)
    }

    @Test func settingsSurviveARelaunchOfTheStore() async {
        let harness = Harness()
        harness.model.settings.menuBarStyle = .icon
        harness.model.settings.leadMinutes = 5
        harness.model.settings.workStartMinutes = 8 * 60
        let restored = SettingsStore(defaults: harness.defaults)
        #expect(restored.menuBarStyle == .icon)
        #expect(restored.leadMinutes == 5)
        #expect(restored.workStartMinutes == 8 * 60)
    }

    @Test func settingsFromAnotherVersionKeepTheKeysTheyHave() {
        let harness = Harness()
        let saved = #"{"leadMinutes": 5, "menuBarStyle": "icon", "weekStart": "someday", "addedLater": true}"#
        harness.defaults.set(Data(saved.utf8), forKey: "nudgely.settings")
        let restored = SettingsStore(defaults: harness.defaults)
        #expect(restored.leadMinutes == 5)
        #expect(restored.menuBarStyle == .icon)
        #expect(restored.weekStart == .system)
        #expect(restored.workStartMinutes == 9 * 60)
        #expect(restored.alertsEnabled)
    }

    @Test func anotherMonthLoadsItsOwnEvents() async throws {
        let harness = Harness()
        await harness.model.reload()
        let calendar = harness.model.calendar
        let day = try #require(calendar.date(byAdding: .day, value: 75, to: calendar.startOfDay(for: Date())))
        let start = day.addingTimeInterval(10 * 3600)
        try harness.model.service.createEvent(NewEventDraft(
            title: "Summit",
            start: start,
            end: start.addingTimeInterval(3600),
            isAllDay: false,
            calendarID: "work",
            location: nil,
            notes: nil,
            recurrence: nil
        ))
        await harness.model.reload()
        #expect(!harness.model.events.contains { $0.title == "Summit" })

        harness.model.select(day: day)
        await harness.model.reload()
        #expect(harness.model.events.contains { $0.title == "Summit" })
        let cell = harness.model.month.days.first { calendar.isDate($0.date, inSameDayAs: day) }
        #expect(cell?.colors.isEmpty == false)
        let section = harness.model.agenda.days.first { $0.dayStart == day }
        #expect(section?.entries.count == 1)
    }

    @Test func allDayEventsAreNotCountedAsLeftToday() async throws {
        let harness = Harness()
        await harness.model.reload()
        let before = harness.model.remainingText
        let today = harness.model.calendar.startOfDay(for: Date())
        try harness.model.service.createEvent(NewEventDraft(
            title: "Holiday",
            start: today,
            end: today.addingTimeInterval(86_399),
            isAllDay: true,
            calendarID: "work",
            location: nil,
            notes: nil,
            recurrence: nil
        ))
        await harness.model.reload()
        #expect(harness.model.events.contains { $0.title == "Holiday" && $0.isAllDay })
        #expect(harness.model.remainingText == before)
    }

    @Test func pressingEnterTwiceSavesOneEvent() async {
        let harness = Harness()
        await harness.model.reload()
        harness.model.quickAddText = "Retro tomorrow 3pm"
        harness.model.quickAddMode = .event
        async let first: Void = harness.model.saveQuickAdd()
        async let second: Void = harness.model.saveQuickAdd()
        _ = await (first, second)
        #expect(harness.model.events.filter { $0.title == "Retro" }.count == 1)
    }

    @Test func anInviteOnTwoCalendarsSurvivesHidingOneCopy() async throws {
        let harness = Harness()
        await harness.model.reload()
        let original = try #require(harness.model.events.first { $0.title == "Planning" })
        var copy = original
        copy.calendarID = "personal"
        let mock = try #require(harness.model.service as? MockCalendarService)
        mock.insert(copy)
        await harness.model.reload()
        // Both copies are kept, but the agenda shows the occurrence once.
        #expect(harness.model.events.filter { $0.id == original.id }.count == 2)
        #expect(harness.model.shownEvents.filter { $0.id == original.id }.count == 1)

        // Hiding the calendar of the first copy leaves the other one on screen.
        harness.model.settings.hiddenCalendarIDs = [original.calendarID]
        #expect(harness.model.shownEvents.contains { $0.id == original.id && $0.calendarID == "personal" })

        // Deleting the visible copy leaves the hidden one alone.
        await harness.model.delete(copy)
        #expect(harness.model.events.filter { $0.id == original.id }.map(\.calendarID) == [original.calendarID])
    }

    @Test func commandBarOrdersRowsByWhatWasTyped() async throws {
        let harness = Harness()
        await harness.model.reload()
        let model = harness.model

        // Nothing typed: every action is offered, and moving the selection stays in bounds.
        model.quickAddText = ""
        let empty = model.commandRows()
        #expect(empty.contains { if case .action(let action) = $0 { return action.id == "join" } else { return false } })
        model.moveCommandSelection(-5)
        #expect(model.commandSelection == 0)
        model.moveCommandSelection(100)
        #expect(model.commandSelection == empty.count - 1)

        // A date or time means "create" comes first.
        model.quickAddText = "Lunch tomorrow 12pm"
        #expect(model.commandRows().first == .create)

        // A plain word searches first and offers create last.
        model.quickAddText = "planning"
        let search = model.commandRows()
        let first = try #require(search.first)
        guard case .event(let event) = first else {
            Issue.record("Expected an event first, got \(first)")
            return
        }
        #expect(event.title == "Planning")
        #expect(search.last == .create)

        // A world-time question shows only the clock.
        model.quickAddText = "time in Tokyo"
        let clock = model.commandRows()
        #expect(clock.count == 1)
        if case .worldTime(let match) = clock.first { #expect(match.timeZone.identifier == "Asia/Tokyo") }

        // Action names match by word prefixes.
        model.quickAddText = "block focus"
        #expect(model.commandRows().first == .action(model.commandActions.first { $0.id == "focus" }!))
    }

    @Test func commandBarActionsAndResultsDoSomething() async throws {
        let harness = Harness()
        await harness.model.reload()
        let model = harness.model

        model.quickAddText = "planning"
        model.commandSelection = 0
        await model.performSelectedCommand()
        #expect(model.commandDetail?.title == "Planning")

        model.commandDetail = nil
        model.availabilityRange = .nextWeek
        // The block goes in a working-hours gap today or tomorrow, measured from the real clock.
        // Make every day a working day so the test passes at any hour and on any weekday
        // (CI runs in UTC, where "Friday 23:47" has no time left and Saturday isn't a working day).
        model.settings.workWeekdays = Set(1...7)
        await model.blockNextFocusTime()
        #expect(model.events.contains { $0.title == "Focus" })
        #expect(model.commandMessage?.hasPrefix("Focus blocked") == true)

        let before = model.uses24HourClock
        model.quickAddText = "24-hour"
        await model.perform(.action(model.commandActions.first { $0.id == "timeFormat" }!))
        #expect(model.uses24HourClock != before)
    }

    @Test func searchReachesBeyondTheAgendaButNotHiddenCalendars() async {
        let harness = Harness()
        await harness.model.reload()
        let model = harness.model
        await model.loadSearchPool()
        #expect(!model.searchPool.isEmpty)
        model.quickAddText = "planning"
        #expect(model.commandRows().contains { if case .event = $0 { return true } else { return false } })
        model.settings.hiddenCalendarIDs = ["work"]
        #expect(!model.commandRows().contains { if case .event(let event) = $0 { return event.calendarID == "work" } else { return false } })
    }

    @Test func editingAnEventSavesNewValuesAndRejectsBadOnes() async throws {
        let harness = Harness()
        await harness.model.reload()
        let model = harness.model
        let planning = try #require(model.events.first { $0.title == "Planning" })
        let start = planning.start.addingTimeInterval(4 * 3600)
        let edit = EventEdit(
            title: "  Planning (moved) ",
            start: start,
            end: start.addingTimeInterval(3600),
            isAllDay: false,
            calendarID: "personal",
            location: "Room 2 ",
            notes: ""
        )
        let updated = try #require(await model.saveEdit(planning, edit: edit, futureEvents: false))
        #expect(updated.title == "Planning (moved)")
        #expect(updated.start == start)
        #expect(updated.calendarID == "personal")
        #expect(updated.location == "Room 2")
        #expect(updated.notes == nil)
        #expect(model.editError == nil)

        var blank = edit
        blank.title = "   "
        #expect(await model.saveEdit(updated, edit: blank, futureEvents: false) == nil)
        #expect(model.editError == "Add a title.")

        var backwards = edit
        backwards.end = start.addingTimeInterval(-60)
        #expect(await model.saveEdit(updated, edit: backwards, futureEvents: false) == nil)
        #expect(model.editError == "The end must be after the start.")
    }

    @Test func focusSessionsFitTheCalendarAndCanBeExtendedOrStopped() async throws {
        let harness = Harness()
        await harness.model.reload()
        let model = harness.model
        let result = model.planFocus(.standard)
        guard case .plan(let plan) = result else {
            // A meeting is about to start right now; the planner refusing is the correct answer.
            #expect(model.startFocus(.standard).contains("not enough time"))
            #expect(model.focus == nil)
            return
        }
        model.startFocus(.standard, title: "Write the spec")
        let session = try #require(model.focus)
        #expect(session.kind == .focus)
        #expect(session.title == "Write the spec")
        #expect(session.end == plan.end)
        #expect(session.total <= 25 * 60 + 1)
        // It never runs into a meeting: it ends at least 5 min before the next one.
        if let next = model.shownEvents.filter({ !$0.isAllDay && $0.myStatus != .declined && $0.start > session.start }).min(by: { $0.start < $1.start }) {
            #expect(session.end <= next.start.addingTimeInterval(-5 * 60))
        }
        // Private by default: nothing on the calendar.
        #expect(session.eventID == nil)

        model.extendFocus(minutes: 5)
        #expect((model.focus?.end ?? .distantPast) >= session.end)

        model.startBreak(minutes: 5)
        #expect(model.focus?.kind == .rest)
        model.stopFocus()
        #expect(model.focus == nil)
    }

    @Test func focusSessionsCanGoOnTheCalendarAndSurviveARelaunch() async throws {
        let harness = Harness()
        await harness.model.reload()
        let model = harness.model
        model.settings.focusWritesToCalendar = true
        guard case .plan = model.planFocus(.minutes(10)) else { return }
        model.startFocus(.minutes(10))
        let session = try #require(model.focus)
        #expect(session.eventID != nil)
        await model.reload()
        #expect(model.events.contains { $0.title == "Focus" })

        // A second model on the same storage picks the session back up.
        let again = AppModel(service: harness.model.service, registerShortcuts: false, defaults: harness.defaults)
        #expect(again.focus?.end == session.end)

        // Stopping within the first minute removes the calendar event again.
        model.stopFocus()
        await model.reload()
        #expect(!model.events.contains { $0.title == "Focus" })
    }

    @Test func commandBarStartsFocusAndTogglesCalmMode() async throws {
        let harness = Harness()
        await harness.model.reload()
        let model = harness.model
        model.quickAddText = "focus 25"
        #expect(model.commandRows() == [.focus(.minutes(25))])
        model.quickAddText = "just 5"
        #expect(model.commandRows() == [.focus(.minutes(5))])
        model.quickAddText = "pomodoro"
        #expect(model.commandRows().first == .action(model.commandActions.first { $0.id == "startFocus" }!))

        #expect(!model.settings.calmMode)
        await model.perform(.action(model.commandActions.first { $0.id == "calm" }!))
        #expect(model.settings.calmMode)
    }

    @Test func availabilitySlotsAreGroupedUnderDayHeadings() async {
        let harness = Harness()
        await harness.model.reload()
        harness.model.availabilityRange = .nextWeek
        let days = harness.model.slotsByDay()
        #expect(!days.isEmpty)
        // One heading per day, each heading different, every slot inside its own day.
        #expect(Set(days.map(\.title)).count == days.count)
        #expect(days.map(\.day) == days.map(\.day).sorted())
        let calendar = harness.model.calendar
        for day in days {
            #expect(!day.slots.isEmpty)
            #expect(day.slots.allSatisfy { calendar.isDate($0.start, inSameDayAs: day.day) })
        }
        #expect(days.flatMap(\.slots).count == harness.model.slots().count)
    }
}

@MainActor
private struct Harness {
    let defaults: UserDefaults
    let model: AppModel

    init(access: CalendarAccess = .fullAccess, stressCount: Int = 0) {
        let name = "nudgely.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        self.defaults = defaults
        model = AppModel(
            service: MockCalendarService(access: access, stressCount: stressCount),
            registerShortcuts: false,
            defaults: defaults
        )
    }
}
