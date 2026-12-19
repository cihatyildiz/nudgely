import Foundation
import Testing
@testable import NudgelyCore

@Test func joinCandidatePrefersTheCurrentMeetingWithALink() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 10, 0, calendar: calendar)
    let current = sampleEvent(
        id: "live",
        start: now.addingTimeInterval(-5 * 60),
        end: now.addingTimeInterval(20 * 60),
        url: "https://zoom.us/j/1"
    )
    let sooner = sampleEvent(
        id: "soon",
        start: now.addingTimeInterval(2 * 60),
        url: "https://meet.google.com/abc-defg-hij"
    )
    let plain = sampleEvent(id: "plain", start: now.addingTimeInterval(-2 * 60), end: now.addingTimeInterval(10 * 60))
    let later = sampleEvent(id: "later", start: now.addingTimeInterval(11 * 60), url: "https://zoom.us/j/9")
    let declined = sampleEvent(
        id: "no",
        start: now.addingTimeInterval(-1 * 60),
        end: now.addingTimeInterval(15 * 60),
        url: "https://zoom.us/j/8",
        status: .declined
    )
    let chosen = NextEventSelector.joinCandidate(in: [sooner, plain, later, declined, current], now: now)
    #expect(chosen?.id == "live")

    let fallback = NextEventSelector.joinCandidate(in: [plain, sooner, later], now: now)
    #expect(fallback?.id == "soon")
    #expect(NextEventSelector.joinCandidate(in: [later, plain], now: now) == nil)
}

@Test func menuBarTitleOmitsTheCountdownAndEmptyStateStaysQuiet() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 10, 0, calendar: calendar)
    let event = sampleEvent(id: "next", title: "Design review", start: now.addingTimeInterval(45 * 60))
    let title = MenuBarContentMaker.make(
        events: [event],
        now: now,
        calendar: calendar,
        style: .title,
        withinHours: 12,
        titleLimit: 20
    )
    #expect(title.text == "Design review")
    #expect(title.accessibilityLabel.contains("45m"))
    let quiet = MenuBarContentMaker.make(
        events: [],
        now: now,
        calendar: calendar,
        style: .countdown,
        withinHours: 12,
        titleLimit: 20
    )
    #expect(quiet.text == nil)
    #expect(quiet.accessibilityLabel == "Nudgely, nothing coming up")
}

@Test func nextBlockUsesTodayThenTomorrow() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 8, 0, calendar: calendar)
    let today = sampleEvent(
        id: "full",
        start: TestCalendars.date(2026, 12, 15, 9, 0, calendar: calendar),
        end: TestCalendars.date(2026, 12, 15, 16, 30, calendar: calendar)
    )
    let slot = AvailabilityFinder.nextBlock(events: [today], duration: 30 * 60, now: now, hours: WorkingHours(), calendar: calendar)
    #expect(slot?.start == TestCalendars.date(2026, 12, 15, 16, 30, calendar: calendar))
    #expect(slot?.end == TestCalendars.date(2026, 12, 15, 17, 0, calendar: calendar))

    let packed = sampleEvent(
        id: "packed",
        start: TestCalendars.date(2026, 12, 15, 9, 0, calendar: calendar),
        end: TestCalendars.date(2026, 12, 15, 17, 0, calendar: calendar)
    )
    let tomorrow = AvailabilityFinder.nextBlock(events: [packed], duration: 60 * 60, now: now, hours: WorkingHours(), calendar: calendar)
    #expect(tomorrow?.start == TestCalendars.date(2026, 12, 16, 9, 0, calendar: calendar))
}

@Test func agendaHonorsDeclinedListsAndAnEmptySelectedDay() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 10, 0, calendar: calendar)
    let declined = sampleEvent(
        id: "declined",
        title: "Skip me",
        start: TestCalendars.date(2026, 12, 15, 12, 0, calendar: calendar),
        status: .declined
    )
    let work = ReminderItem(id: "work", title: "File expenses", due: now, isCompleted: false, listID: "work", listColorHex: "CC0000")
    let home = ReminderItem(id: "home", title: "Buy milk", due: now, isCompleted: false, listID: "home", listColorHex: "00CC00")
    let selected = TestCalendars.date(2026, 12, 20, calendar: calendar)

    let shown = AgendaBuilder.build(
        events: [declined],
        reminders: [work, home],
        now: now,
        calendar: calendar,
        includeDeclined: true,
        visibleReminderListIDs: ["work"],
        alwaysInclude: selected
    )
    #expect(shown.days[0].entries.contains { $0.id == "event:declined" })
    #expect(shown.days[0].entries.contains { $0.id == "reminder:work" })
    #expect(!shown.days[0].entries.contains { $0.id == "reminder:home" })
    let empty = shown.days.first { $0.id == "2026-12-20" }
    #expect(empty?.entries.isEmpty == true)
}

@Test func agendaAddsASelectedDayOutsideTheWindow() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 10, 0, calendar: calendar)
    let past = sampleEvent(id: "past", start: TestCalendars.date(2026, 12, 1, 9, 0, calendar: calendar))
    let far = sampleEvent(id: "far", start: TestCalendars.date(2027, 1, 20, 9, 0, calendar: calendar))
    let late = ReminderItem(
        id: "late",
        title: "Renew passport",
        due: TestCalendars.date(2026, 12, 1, 8, 0, calendar: calendar),
        isCompleted: false,
        listID: "home",
        listColorHex: "00CC00"
    )

    let unselected = AgendaBuilder.build(events: [past, far], reminders: [late], now: now, calendar: calendar)
    #expect(unselected.days.map(\.id) == ["2026-12-15"])

    let before = AgendaBuilder.build(
        events: [past, far],
        reminders: [late],
        now: now,
        calendar: calendar,
        alwaysInclude: TestCalendars.date(2026, 12, 1, calendar: calendar)
    )
    #expect(before.days.map(\.id) == ["2026-12-01", "2026-12-15"])
    #expect(before.days[0].heading == .date)
    // The overdue reminder stays under Today only, so no row id appears twice.
    #expect(before.days[0].entries.map(\.id) == ["event:past"])
    #expect(before.days[1].entries.map(\.id) == ["reminder:late"])

    let after = AgendaBuilder.build(
        events: [past, far],
        now: now,
        calendar: calendar,
        alwaysInclude: TestCalendars.date(2027, 1, 20, calendar: calendar)
    )
    #expect(after.days.map(\.id) == ["2026-12-15", "2027-01-20"])
    #expect(after.days[1].entries.map(\.id) == ["event:far"])
}

@Test func alertsTreatExtraDomainsAsMeetingLinks() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 10, 0, calendar: calendar)
    let custom = sampleEvent(
        id: "room",
        start: now.addingTimeInterval(5 * 60),
        notes: "https://meet.acme.test/room/1"
    )
    let settings = AlertScheduleSettings(enabled: true, lead: 60, linksOnly: true, excludedCalendarIDs: [])
    let ignored = AlertScheduler.schedule(events: [custom], now: now, settings: settings, alreadyHandled: [])
    #expect(ignored.isEmpty)
    let scheduled = AlertScheduler.schedule(
        events: [custom],
        now: now,
        settings: settings,
        alreadyHandled: [],
        extraDomains: ["meet.acme.test"]
    )
    #expect(scheduled.map(\.eventID) == ["room"])
}

@Test func brokenOccurrenceIDsDoNotInventADate() {
    #expect(OccurrenceID.start(from: "no-separator") == nil)
    #expect(OccurrenceID.start(from: "ext|not-a-date") == nil)
}
