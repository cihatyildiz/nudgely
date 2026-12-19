import Foundation
import Testing
@testable import NudgelyCore

struct QuickFixture: Sendable, CustomTestStringConvertible {
    var input: String
    var title: String
    var start: [Int] = []
    var end: [Int] = []
    var recurrence: String?
    var location: String?
    var hint: String?
    var locale: String = "en_GB"
    var reminder: Bool = false
    var allDay: Bool = false
    var testDescription: String { input.isEmpty ? "empty" : input }
}

@Test(arguments: quickFixtures)
func parsesQuickAdd(_ fixture: QuickFixture) {
    let calendar = TestCalendars.make(timeZone: "Europe/Istanbul", locale: fixture.locale, firstWeekday: fixture.locale == "en_US" ? 1 : 2)
    let now = TestCalendars.date(2026, 12, 15, 10, 7, calendar: calendar)
    let parsed = QuickAddParser.parse(fixture.input, now: now, calendar: calendar, mode: fixture.reminder ? .reminder : .event)
    #expect(parsed.title == fixture.title)
    #expect(parsed.location == fixture.location)
    #expect(parsed.calendarHint == fixture.hint)
    #expect(parsed.isAllDay == fixture.allDay)
    #expect(recurrenceName(parsed.recurrence) == fixture.recurrence)
    if fixture.start.isEmpty {
        #expect(parsed.start == nil)
    } else {
        #expect(parsed.start == stamp(fixture.start, calendar: calendar))
    }
    if fixture.end.isEmpty {
        #expect(parsed.end == nil)
    } else {
        #expect(parsed.end == stamp(fixture.end, calendar: calendar))
    }
}

@Test func trickyTitlesAreNotTokenised() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 10, 7, calendar: calendar)
    let feedback = QuickAddParser.parse("Ask for feedback", now: now, calendar: calendar)
    #expect(feedback.tokens.isEmpty)
    #expect(feedback.title == "Ask for feedback")
    let roadmap = QuickAddParser.parse("Look at roadmap", now: now, calendar: calendar)
    #expect(roadmap.tokens.isEmpty)
    let options = QuickAddParser.parse("Look at 3 options", now: now, calendar: calendar)
    #expect(!options.tokens.contains { $0.kind == .time })
    let lunch = QuickAddParser.parse("Lunch with Sara tomorrow 12pm", now: now, calendar: calendar)
    #expect(lunch.tokens.contains { $0.kind == .date })
    #expect(lunch.tokens.contains { $0.kind == .time })
}

private func stamp(_ parts: [Int], calendar: Calendar) -> Date {
    TestCalendars.date(parts[0], parts[1], parts[2], parts[3], parts[4], calendar: calendar)
}

private func recurrenceName(_ recurrence: QuickAddRecurrence?) -> String? {
    switch recurrence {
    case nil: return nil
    case .daily: return "daily"
    case .weekdays: return "weekdays"
    case .weekly: return "weekly"
    case .monthly: return "monthly"
    case .weeklyOn(let weekday): return "weekday-\(weekday)"
    }
}

private let quickFixtures: [QuickFixture] = [
    QuickFixture(input: "Lunch with Sara tomorrow 12pm", title: "Lunch with Sara", start: [2026, 12, 16, 12, 0], end: [2026, 12, 16, 12, 30]),
    QuickFixture(input: "Team sync every monday 10am for 1h", title: "Team sync", start: [2026, 12, 21, 10, 0], end: [2026, 12, 21, 11, 0], recurrence: "weekday-2"),
    QuickFixture(input: "Dentist dec 24 3:30pm @Smile Clinic", title: "Dentist", start: [2026, 12, 24, 15, 30], end: [2026, 12, 24, 16, 0], location: "Smile Clinic"),
    QuickFixture(input: "Deep work 2-4pm", title: "Deep work", start: [2026, 12, 15, 14, 0], end: [2026, 12, 15, 16, 0]),
    QuickFixture(input: "Call mom fri", title: "Call mom", start: [2026, 12, 18, 10, 30], end: [2026, 12, 18, 11, 0]),
    QuickFixture(input: "Standup every weekday 9:30 for 15m /work", title: "Standup", start: [2026, 12, 16, 9, 30], end: [2026, 12, 16, 9, 45], recurrence: "weekdays", hint: "work"),
    QuickFixture(input: "Review PR", title: "Review PR", start: [2026, 12, 15, 10, 30], end: [2026, 12, 15, 11, 0]),
    QuickFixture(input: "Flight next tuesday 06:45 for 3.5 hours", title: "Flight", start: [2026, 12, 22, 6, 45], end: [2026, 12, 22, 10, 15]),
    QuickFixture(input: "Party midnight", title: "Party", start: [2026, 12, 16, 0, 0], end: [2026, 12, 16, 0, 30]),
    QuickFixture(input: "Meet at 5", title: "Meet", start: [2026, 12, 15, 17, 0], end: [2026, 12, 15, 17, 30]),
    QuickFixture(input: "Ask for feedback", title: "Ask for feedback", start: [2026, 12, 15, 10, 30], end: [2026, 12, 15, 11, 0]),
    QuickFixture(input: "Look at roadmap", title: "Look at roadmap", start: [2026, 12, 15, 10, 30], end: [2026, 12, 15, 11, 0]),
    QuickFixture(input: "12/24 3pm", title: "", start: [2026, 12, 24, 15, 0], end: [2026, 12, 24, 15, 30], locale: "en_US"),
    QuickFixture(input: "24/12 3pm", title: "", start: [2026, 12, 24, 15, 0], end: [2026, 12, 24, 15, 30], locale: "en_GB"),
    QuickFixture(input: "Meet 24/12 3pm", title: "Meet 24/12", start: [2026, 12, 15, 15, 0], end: [2026, 12, 15, 15, 30], locale: "en_US"),
    QuickFixture(input: "today 15:00", title: "", start: [2026, 12, 15, 15, 0], end: [2026, 12, 15, 15, 30]),
    QuickFixture(input: "tomorrow noon", title: "", start: [2026, 12, 16, 12, 0], end: [2026, 12, 16, 12, 30]),
    QuickFixture(input: "in 3 days", title: "", start: [2026, 12, 18, 10, 30], end: [2026, 12, 18, 11, 0]),
    QuickFixture(input: "every day 8am", title: "", start: [2026, 12, 16, 8, 0], end: [2026, 12, 16, 8, 30], recurrence: "daily"),
    QuickFixture(input: "weekly 4pm", title: "", start: [2026, 12, 15, 16, 0], end: [2026, 12, 15, 16, 30], recurrence: "weekly"),
    QuickFixture(input: "monthly 1pm", title: "", start: [2026, 12, 15, 13, 0], end: [2026, 12, 15, 13, 30], recurrence: "monthly"),
    QuickFixture(input: "14:00–15:30 Design review", title: "Design review", start: [2026, 12, 15, 14, 0], end: [2026, 12, 15, 15, 30]),
    QuickFixture(input: "Breakfast 8am", title: "Breakfast", start: [2026, 12, 16, 8, 0], end: [2026, 12, 16, 8, 30]),
    QuickFixture(input: "Stretch for 45m", title: "Stretch", start: [2026, 12, 15, 10, 30], end: [2026, 12, 15, 11, 15]),
    QuickFixture(input: "Meet 3:30pm for 1.5 hours", title: "Meet", start: [2026, 12, 15, 15, 30], end: [2026, 12, 15, 17, 0]),
    QuickFixture(input: "in 3 days 9am", title: "", start: [2026, 12, 18, 9, 0], end: [2026, 12, 18, 9, 30]),
    QuickFixture(input: "Fri 9am", title: "", start: [2026, 12, 18, 9, 0], end: [2026, 12, 18, 9, 30]),
    QuickFixture(input: "next friday 5pm", title: "", start: [2026, 12, 18, 17, 0], end: [2026, 12, 18, 17, 30]),
    QuickFixture(input: "Gym 6-7pm", title: "Gym", start: [2026, 12, 15, 18, 0], end: [2026, 12, 15, 19, 0]),
    QuickFixture(input: "Call 17:00 for 20m", title: "Call", start: [2026, 12, 15, 17, 0], end: [2026, 12, 15, 17, 20]),
    QuickFixture(input: "December 24 11:00", title: "", start: [2026, 12, 24, 11, 0], end: [2026, 12, 24, 11, 30]),
    QuickFixture(input: "Dinner @Home", title: "Dinner", start: [2026, 12, 15, 10, 30], end: [2026, 12, 15, 11, 0], location: "Home"),
    QuickFixture(input: "/personal Planning", title: "Planning", start: [2026, 12, 15, 10, 30], end: [2026, 12, 15, 11, 0], hint: "personal"),
    QuickFixture(input: "Lunch tomorrow at noon for 2h @Cafe /work", title: "Lunch", start: [2026, 12, 16, 12, 0], end: [2026, 12, 16, 14, 0], location: "Cafe", hint: "work"),
    QuickFixture(input: "Meet at 5pm", title: "Meet", start: [2026, 12, 15, 17, 0], end: [2026, 12, 15, 17, 30]),
    QuickFixture(input: "Meet at 5am", title: "Meet", start: [2026, 12, 16, 5, 0], end: [2026, 12, 16, 5, 30]),
    QuickFixture(input: "Ask for 5 minutes", title: "Ask", start: [2026, 12, 15, 10, 30], end: [2026, 12, 15, 10, 35]),
    QuickFixture(input: "Project sync 10am-11:30am", title: "Project sync", start: [2026, 12, 15, 10, 0], end: [2026, 12, 15, 11, 30]),
    QuickFixture(input: "Standup 9:30am every weekday", title: "Standup", start: [2026, 12, 16, 9, 30], end: [2026, 12, 16, 10, 0], recurrence: "weekdays"),
    QuickFixture(input: "Look at 3 options", title: "Look at 3 options", start: [2026, 12, 15, 10, 30], end: [2026, 12, 15, 11, 0]),
    QuickFixture(input: "Focus mon", title: "Focus", start: [2026, 12, 21, 10, 30], end: [2026, 12, 21, 11, 0]),
    QuickFixture(input: "Note tue", title: "Note", start: [2026, 12, 15, 10, 30], end: [2026, 12, 15, 11, 0]),
    QuickFixture(input: "Plan every monday", title: "Plan", start: [2026, 12, 21, 10, 30], end: [2026, 12, 21, 11, 0], recurrence: "weekday-2"),
    QuickFixture(input: "dec 10 archive", title: "archive", start: [2027, 12, 10, 10, 30], end: [2027, 12, 10, 11, 0]),
    QuickFixture(input: "all day retreat tomorrow", title: "retreat", start: [2026, 12, 16, 0, 0], end: [2026, 12, 17, 0, 0], allDay: true),
    QuickFixture(input: "Meet at 5 tomorrow", title: "Meet", start: [2026, 12, 16, 17, 0], end: [2026, 12, 16, 17, 30]),
    QuickFixture(input: "1/5/2027 9:00", title: "", start: [2027, 1, 5, 9, 0], end: [2027, 1, 5, 9, 30], locale: "en_US"),
    QuickFixture(input: "5/1/2027 9:00", title: "", start: [2027, 1, 5, 9, 0], end: [2027, 1, 5, 9, 30], locale: "en_GB"),
    QuickFixture(input: "Buy milk", title: "Buy milk", reminder: true),
    QuickFixture(input: "Buy milk tomorrow 6pm", title: "Buy milk", start: [2026, 12, 16, 18, 0], end: [2026, 12, 16, 18, 30], reminder: true),
    QuickFixture(input: "   Deep   work  ", title: "Deep work", start: [2026, 12, 15, 10, 30], end: [2026, 12, 15, 11, 0]),
    // Bare hours on another day, and range ends read from the start time.
    QuickFixture(input: "Dentist tomorrow at 9", title: "Dentist", start: [2026, 12, 16, 9, 0], end: [2026, 12, 16, 9, 30]),
    QuickFixture(input: "Dinner tomorrow at 7", title: "Dinner", start: [2026, 12, 16, 19, 0], end: [2026, 12, 16, 19, 30]),
    QuickFixture(input: "Workshop tomorrow 10-12", title: "Workshop", start: [2026, 12, 16, 10, 0], end: [2026, 12, 16, 12, 0]),
    QuickFixture(input: "Sync tomorrow 11-1", title: "Sync", start: [2026, 12, 16, 11, 0], end: [2026, 12, 16, 13, 0]),
    QuickFixture(input: "Review tomorrow 9:30-11", title: "Review", start: [2026, 12, 16, 9, 30], end: [2026, 12, 16, 11, 0]),
    QuickFixture(input: "Call at 11-12", title: "Call", start: [2026, 12, 15, 11, 0], end: [2026, 12, 15, 12, 0]),
    QuickFixture(input: "Planning from 2-4", title: "Planning", start: [2026, 12, 15, 14, 0], end: [2026, 12, 15, 16, 0]),
    // Ordinary titles that must stay titles.
    QuickFixture(input: "Email bob@example.com tomorrow", title: "Email bob@example.com", start: [2026, 12, 16, 10, 30], end: [2026, 12, 16, 11, 0]),
    QuickFixture(input: "Release 1.5 notes", title: "Release 1.5 notes", start: [2026, 12, 15, 10, 30], end: [2026, 12, 15, 11, 0]),
    QuickFixture(input: "Read chapters 3-4", title: "Read chapters 3-4", start: [2026, 12, 15, 10, 30], end: [2026, 12, 15, 11, 0]),
    QuickFixture(input: "Buy sun cream", title: "Buy sun cream", start: [2026, 12, 15, 10, 30], end: [2026, 12, 15, 11, 0]),
    QuickFixture(input: "Weekly sync tomorrow 10am", title: "Weekly sync", start: [2026, 12, 16, 10, 0], end: [2026, 12, 16, 10, 30]),
    QuickFixture(input: "Brunch on sat", title: "Brunch", start: [2026, 12, 19, 10, 30], end: [2026, 12, 19, 11, 0]),
    QuickFixture(input: "Meet 24.12.2026 3pm", title: "Meet", start: [2026, 12, 24, 15, 0], end: [2026, 12, 24, 15, 30]),
    QuickFixture(input: "Workshop fri 10-12", title: "Workshop", start: [2026, 12, 18, 10, 0], end: [2026, 12, 18, 12, 0]),
    QuickFixture(input: "Lunch on friday", title: "Lunch", start: [2026, 12, 18, 10, 30], end: [2026, 12, 18, 11, 0]),
]


@Test func everyWeekdayTypedOnAWeekendStartsOnMonday() {
    let calendar = TestCalendars.make(timeZone: "Europe/Istanbul", locale: "en_GB", firstWeekday: 2)
    // Saturday 19 December 2026, 10:07.
    let saturday = TestCalendars.date(2026, 12, 19, 10, 7, calendar: calendar)
    let parsed = QuickAddParser.parse("Standup every weekday 9am", now: saturday, calendar: calendar)
    #expect(parsed.title == "Standup")
    #expect(parsed.recurrence == .weekdays)
    #expect(parsed.start == TestCalendars.date(2026, 12, 21, 9, 0, calendar: calendar))
}
