import Foundation
import Testing
@testable import NudgelyCore

@Test func occurrenceIDUsesExternalIdentifierAndStart() {
    let start = TestCalendars.date(2026, 12, 15, 9, 0, calendar: TestCalendars.istanbul)
    let id = OccurrenceID.make(externalIdentifier: "ext|abc", start: start)
    #expect(id.hasPrefix("ext|abc|"))
    #expect(OccurrenceID.start(from: id) == Date(timeIntervalSince1970: start.timeIntervalSince1970.rounded()))
}

@Test func countdownFormatsAbsoluteIntervals() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 10, 0, calendar: calendar)
    #expect(CountdownFormatter.upcoming(from: now, to: now.addingTimeInterval(45 * 60)) == "45m")
    #expect(CountdownFormatter.upcoming(from: now, to: now.addingTimeInterval((80 * 60))) == "1h 20m")
    #expect(CountdownFormatter.upcoming(from: now, to: now.addingTimeInterval(2 * 3600)) == "2h")
    #expect(CountdownFormatter.upcoming(from: now, to: now.addingTimeInterval(20)) == "now")
    #expect(CountdownFormatter.remaining(from: now, to: now.addingTimeInterval(12 * 60)) == "12m left")
    #expect(CountdownFormatter.remaining(from: now, to: now.addingTimeInterval(30)) == "now")
}

@Test func countdownCrossesMidnight() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 23, 50, calendar: calendar)
    let start = TestCalendars.date(2026, 12, 16, 0, 10, calendar: calendar)
    #expect(CountdownFormatter.upcoming(from: now, to: start) == "20m")
}

@Test func countdownUsesRealTimeAcrossDST() {
    let calendar = TestCalendars.newYork
    let springNow = TestCalendars.date(2026, 3, 8, 1, 30, calendar: calendar)
    let springStart = TestCalendars.date(2026, 3, 8, 3, 30, calendar: calendar)
    #expect(springStart.timeIntervalSince(springNow) == 60 * 60)
    #expect(CountdownFormatter.upcoming(from: springNow, to: springStart) == "1h")

    let fallNow = TestCalendars.date(2026, 10, 31, 23, 30, calendar: calendar)
    let fallStart = TestCalendars.date(2026, 11, 1, 3, 0, calendar: calendar)
    let fallMinutes = Int(fallStart.timeIntervalSince(fallNow) / 60)
    // Wall clock says 3h 30m, but the repeated hour makes the real interval 4h 30m.
    #expect(fallMinutes == 270)
    #expect(CountdownFormatter.upcoming(from: fallNow, to: fallStart) == "4h 30m")
}

@Test func selectorSkipsAllDayAndDeclinedAndHonorsTheWindow() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 10, 0, calendar: calendar)
    let allDay = sampleEvent(
        id: "all",
        start: TestCalendars.date(2026, 12, 15, calendar: calendar),
        end: TestCalendars.date(2026, 12, 16, calendar: calendar),
        isAllDay: true
    )
    let declined = sampleEvent(
        id: "no",
        start: now.addingTimeInterval(15 * 60),
        status: .declined
    )
    let later = sampleEvent(id: "later", title: "Later", start: now.addingTimeInterval(3 * 3600))
    let soon = sampleEvent(id: "soon", title: "Soon", start: now.addingTimeInterval(40 * 60))
    let far = sampleEvent(id: "far", title: "Far", start: now.addingTimeInterval(20 * 3600))
    let chosen = NextEventSelector.next(
        in: [allDay, declined, later, soon, far],
        now: now,
        withinHours: 12,
        calendar: calendar
    )
    #expect(chosen?.id == "soon")
}

@Test func selectorPrefersTheInProgressEvent() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 10, 0, calendar: calendar)
    let current = sampleEvent(
        id: "now",
        title: "Live",
        start: now.addingTimeInterval(-20 * 60),
        end: now.addingTimeInterval(12 * 60)
    )
    let next = sampleEvent(id: "next", start: now.addingTimeInterval(15 * 60))
    let chosen = NextEventSelector.next(in: [next, current], now: now, withinHours: 12, calendar: calendar)
    #expect(chosen?.id == "now")
    let label = MenuBarContentMaker.make(
        events: [current],
        now: now,
        calendar: calendar,
        style: .countdown,
        withinHours: 12,
        titleLimit: 20
    )
    #expect(label.text == "now: Live, 12m left")
}

@Test func menuBarTruncatesAndHidesTextForIconStyle() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 10, 0, calendar: calendar)
    let event = sampleEvent(
        id: "long",
        title: "Architecture review with platform",
        start: now.addingTimeInterval(45 * 60)
    )
    #expect(MenuBarContentMaker.truncate(event.title, limit: 20).count == 20)
    let icon = MenuBarContentMaker.make(
        events: [event],
        now: now,
        calendar: calendar,
        style: .icon,
        withinHours: 12,
        titleLimit: 20
    )
    #expect(icon.text == nil)
    #expect(icon.accessibilityLabel.contains("Architecture review"))
}

@Test func menuBarClockLandsOnTheHalfMinute() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 10, 7, calendar: calendar).addingTimeInterval(20)
    let next = MenuBarClock.nextFire(after: now, calendar: calendar)
    let parts = calendar.dateComponents([.hour, .minute, .second], from: next)
    #expect(parts.hour == 10)
    #expect(parts.minute == 7)
    #expect(parts.second == 30)

    let exact = TestCalendars.date(2026, 12, 15, 10, 7, calendar: calendar).addingTimeInterval(30)
    let following = MenuBarClock.nextFire(after: exact, calendar: calendar)
    #expect(calendar.component(.minute, from: following) == 8)
    #expect(calendar.component(.second, from: following) == 0)
}

@Test func monthGridRespectsFirstWeekdayAndCapsColors() {
    let now = TestCalendars.date(2026, 12, 15, 10, 0, calendar: TestCalendars.istanbul)
    let monday = TestCalendars.make(timeZone: "Europe/Istanbul", locale: "en_GB", firstWeekday: 2)
    let sunday = TestCalendars.make(timeZone: "Europe/Istanbul", locale: "en_US", firstWeekday: 1)
    let month = TestCalendars.date(2026, 12, 1, calendar: monday)
    let events = [
        sampleEvent(id: "a", start: TestCalendars.date(2026, 12, 1, 9, 0, calendar: monday), color: "AA0000"),
        sampleEvent(id: "b", start: TestCalendars.date(2026, 12, 1, 11, 0, calendar: monday), color: "00AA00"),
        sampleEvent(id: "c", start: TestCalendars.date(2026, 12, 1, 13, 0, calendar: monday), color: "0000AA"),
        sampleEvent(id: "d", start: TestCalendars.date(2026, 12, 1, 15, 0, calendar: monday), color: "AAAA00"),
        sampleEvent(id: "same", start: TestCalendars.date(2026, 12, 1, 16, 0, calendar: monday), color: "AA0000")
    ]
    let mondayGrid = MonthGrid.make(month: month, events: events, now: now, calendar: monday)
    let sundayGrid = MonthGrid.make(month: month, events: events, now: now, calendar: sunday)
    #expect(mondayGrid.days.count == 42)
    #expect(sundayGrid.days.count == 42)
    #expect(mondayGrid.title.contains("December"))
    #expect(mondayGrid.title.contains("2026"))
    #expect(monday.component(.weekday, from: mondayGrid.days[0].date) == 2)
    #expect(sunday.component(.weekday, from: sundayGrid.days[0].date) == 1)
    let decemberFirst = mondayGrid.days.first { monday.isDate($0.date, inSameDayAs: month) }
    #expect(decemberFirst?.isInMonth == true)
    #expect(decemberFirst?.colors == ["AA0000", "00AA00", "0000AA"])
    let today = mondayGrid.days.first { $0.isToday }
    #expect(monday.isDate(today?.date ?? .distantPast, inSameDayAs: now))
    #expect(mondayGrid.days[0].isInMonth == false)
}

@Test func agendaGroupsFourteenDaysAndHidesDeclined() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 10, 7, calendar: calendar)
    let allDay = sampleEvent(
        id: "all",
        title: "Offsite",
        start: TestCalendars.date(2026, 12, 15, calendar: calendar),
        end: TestCalendars.date(2026, 12, 17, calendar: calendar),
        isAllDay: true
    )
    let spill = sampleEvent(
        id: "spill",
        title: "Red eye",
        start: TestCalendars.date(2026, 12, 15, 22, 0, calendar: calendar),
        end: TestCalendars.date(2026, 12, 16, 1, 0, calendar: calendar)
    )
    let declined = sampleEvent(
        id: "declined",
        title: "Skip me",
        start: TestCalendars.date(2026, 12, 15, 12, 0, calendar: calendar),
        status: .declined
    )
    let tomorrow = sampleEvent(
        id: "tmrw",
        title: "Demo",
        start: TestCalendars.date(2026, 12, 16, 9, 0, calendar: calendar)
    )
    let thursdayEvent = sampleEvent(
        id: "thu",
        title: "Review",
        start: TestCalendars.date(2026, 12, 17, 9, 0, calendar: calendar)
    )
    let timed = sampleEvent(
        id: "timed",
        title: "Standup",
        start: TestCalendars.date(2026, 12, 15, 9, 0, calendar: calendar)
    )
    let overdue = ReminderItem(id: "over", title: "File expenses", due: TestCalendars.date(2026, 12, 14, 18, 0, calendar: calendar), isCompleted: false, listID: "list", listColorHex: "CC0000")
    let dueToday = ReminderItem(id: "today", title: "Buy milk", due: TestCalendars.date(2026, 12, 15, 18, 0, calendar: calendar), isCompleted: false, listID: "list", listColorHex: "CC0000")
    let dueTomorrow = ReminderItem(id: "tmr", title: "Pack", due: TestCalendars.date(2026, 12, 16, 8, 0, calendar: calendar), isCompleted: false, listID: "list", listColorHex: "CC0000")
    let anytime = ReminderItem(id: "any", title: "Read paper", due: nil, isCompleted: false, listID: "list", listColorHex: "CC0000")
    let done = ReminderItem(id: "done", title: "Sent", due: now, isCompleted: true, listID: "list", listColorHex: "CC0000")

    let agenda = AgendaBuilder.build(
        events: [timed, allDay, spill, declined, tomorrow, thursdayEvent],
        reminders: [anytime, dueTomorrow, dueToday, overdue, done],
        now: now,
        calendar: calendar
    )
    #expect(agenda.days.first?.title == "Today")
    let todayIDs = agenda.days[0].entries.map(\.id)
    #expect(todayIDs.contains("event:all"))
    #expect(todayIDs.contains("event:spill"))
    #expect(todayIDs.contains("event:timed"))
    #expect(!todayIDs.contains("event:declined"))
    #expect(todayIDs.first == "event:all")
    #expect(todayIDs.contains("reminder:over"))
    #expect(todayIDs.contains("reminder:today"))
    if case .reminder(_, let overdueFlag) = agenda.days[0].entries.first(where: { $0.id == "reminder:over" }) {
        #expect(overdueFlag)
    } else {
        Issue.record("Missing overdue reminder")
    }
    #expect(agenda.days[1].title == "Tomorrow")
    let tomorrowIDs = agenda.days[1].entries.map(\.id)
    #expect(tomorrowIDs.contains("event:all"))
    #expect(tomorrowIDs.contains("event:spill"))
    #expect(tomorrowIDs.contains("event:tmrw"))
    #expect(tomorrowIDs.contains("reminder:tmr"))
    #expect(agenda.days.contains { $0.heading == .anytime && $0.entries.map(\.id) == ["reminder:any"] })
    #expect(!agenda.days.contains { $0.entries.contains { $0.id == "reminder:done" } })
    let thursday = agenda.days.first { $0.id == "2026-12-17" }
    #expect(thursday?.title.contains("Thursday") == true)
}

@Test func dateOnlyRemindersAreOverdueOnlyAfterTheirDay() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 10, 7, calendar: calendar)
    let today = TestCalendars.date(2026, 12, 15, calendar: calendar)
    let yesterday = TestCalendars.date(2026, 12, 14, calendar: calendar)
    let dueToday = ReminderItem(id: "today", title: "Call the bank", due: today, hasDueTime: false, isCompleted: false, listID: "list", listColorHex: "CC0000")
    let dueYesterday = ReminderItem(id: "yesterday", title: "Renew passport", due: yesterday, hasDueTime: false, isCompleted: false, listID: "list", listColorHex: "CC0000")
    let timedEarlier = ReminderItem(id: "timed", title: "Take pills", due: TestCalendars.date(2026, 12, 15, 9, 0, calendar: calendar), isCompleted: false, listID: "list", listColorHex: "CC0000")

    let agenda = AgendaBuilder.build(events: [], reminders: [dueToday, dueYesterday, timedEarlier], now: now, calendar: calendar)
    func overdue(_ id: String) -> Bool? {
        for entry in agenda.days[0].entries {
            if case .reminder(let item, let flag) = entry, item.id == id { return flag }
        }
        return nil
    }
    #expect(overdue("today") == false)
    #expect(overdue("yesterday") == true)
    #expect(overdue("timed") == true)
}
