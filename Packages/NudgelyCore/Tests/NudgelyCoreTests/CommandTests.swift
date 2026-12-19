import Foundation
import Testing
@testable import NudgelyCore

@Test func searchMatchesEveryWordAcrossTitleLocationAndNotes() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 10, 0, calendar: calendar)
    let pastPlanning = sampleEvent(id: "past", title: "Q4 planning", start: TestCalendars.date(2026, 12, 1, 9, 0, calendar: calendar))
    let olderPlanning = sampleEvent(id: "older", title: "Q3 planning", start: TestCalendars.date(2026, 9, 1, 9, 0, calendar: calendar))
    let nextPlanning = sampleEvent(id: "next", title: "Q1 Planning", start: TestCalendars.date(2026, 12, 20, 9, 0, calendar: calendar))
    let laterPlanning = sampleEvent(id: "later", title: "Planning review", start: TestCalendars.date(2027, 1, 5, 9, 0, calendar: calendar))
    let notesOnly = sampleEvent(id: "notes", title: "Sync", start: TestCalendars.date(2026, 12, 16, 9, 0, calendar: calendar), notes: "Agenda: planning for Q1")
    let café = sampleEvent(id: "cafe", title: "Coffee", start: TestCalendars.date(2026, 12, 17, 9, 0, calendar: calendar), location: "Café Nero, Kadıköy")
    let events = [pastPlanning, olderPlanning, nextPlanning, laterPlanning, notesOnly, café]

    // Title hits first: upcoming soonest first, then past most recent first. Notes-only hits last.
    #expect(EventSearch.results(for: "planning", in: events, now: now).map(\.id) == ["next", "later", "past", "older", "notes"])
    // Every word must match, in any order.
    #expect(EventSearch.results(for: "q1 planning", in: events, now: now).map(\.id) == ["next", "notes"])
    // Case and accents don't matter, and location counts.
    #expect(EventSearch.results(for: "cafe kadikoy", in: events, now: now).map(\.id) == ["cafe"])
    #expect(EventSearch.results(for: "   ", in: events, now: now).isEmpty)
    #expect(EventSearch.results(for: "planning", in: events, now: now, limit: 2).count == 2)
}

@Test func worldTimeReadsQuestionsButLeavesPlainWordsForSearch() throws {
    #expect(WorldTime.match("time in Tokyo")?.timeZone.identifier == "Asia/Tokyo")
    #expect(WorldTime.match("What time is it in NYC?")?.place == "New York")
    #expect(WorldTime.match("london time")?.timeZone.identifier == "Europe/London")
    #expect(WorldTime.match("time in sf")?.timeZone.identifier == "America/Los_Angeles")
    #expect(WorldTime.match("time in Bangalore")?.timeZone.identifier == "Asia/Kolkata")
    #expect(WorldTime.match("time in São Paulo")?.timeZone.identifier == "America/Sao_Paulo")
    #expect(WorldTime.match("utc time")?.place == "UTC")
    #expect(WorldTime.match("utc time")?.timeZone.secondsFromGMT() == 0)
    #expect(WorldTime.match("tokyo") == nil)
    #expect(WorldTime.match("lunch time") == nil)
    #expect(WorldTime.match("time in narnia") == nil)

    let calendar = TestCalendars.istanbul
    let evening = TestCalendars.date(2026, 12, 15, 20, 30, calendar: calendar)
    let tokyo = try #require(WorldTime.match("time in Tokyo"))
    let there = WorldTime.describe(tokyo, now: evening, calendar: calendar, use24Hour: true)
    #expect(there.time == "02:30")
    #expect(there.detail == "tomorrow · 6h ahead")
    let india = try #require(WorldTime.zone(forPlace: "Mumbai"))
    #expect(WorldTime.describe(india, now: evening, calendar: calendar, use24Hour: true).detail == "2h 30m ahead")
    let newYork = try #require(WorldTime.zone(forPlace: "New York"))
    #expect(WorldTime.describe(newYork, now: evening, calendar: calendar, use24Hour: true) == ("12:30", "8h behind"))
}

@Test func commandMatcherUsesWordPrefixes() {
    #expect(CommandMatcher.matches("cop ag", title: "Copy today's agenda"))
    #expect(CommandMatcher.matches("join", title: "Join next meeting"))
    #expect(CommandMatcher.matches("pref", title: "Open Settings", keywords: ["preferences"]))
    #expect(!CommandMatcher.matches("j", title: "Join next meeting"))
    #expect(!CommandMatcher.matches("lunch tomorrow", title: "Join next meeting"))
}

@Test func agendaTextListsTheDayWithoutDeclinedMeetings() {
    let calendar = TestCalendars.istanbul
    let day = TestCalendars.date(2026, 12, 15, 8, 0, calendar: calendar)
    let events = [
        sampleEvent(id: "b", title: "Planning", start: TestCalendars.date(2026, 12, 15, 10, 0, calendar: calendar), end: TestCalendars.date(2026, 12, 15, 11, 0, calendar: calendar)),
        sampleEvent(id: "a", title: "Standup", start: TestCalendars.date(2026, 12, 15, 9, 30, calendar: calendar), end: TestCalendars.date(2026, 12, 15, 9, 45, calendar: calendar)),
        sampleEvent(id: "all", title: "Offsite", start: TestCalendars.date(2026, 12, 15, calendar: calendar), end: TestCalendars.date(2026, 12, 16, calendar: calendar), isAllDay: true),
        sampleEvent(id: "no", title: "Skipped", start: TestCalendars.date(2026, 12, 15, 12, 0, calendar: calendar), status: .declined),
        sampleEvent(id: "tomorrow", title: "Later", start: TestCalendars.date(2026, 12, 16, 9, 0, calendar: calendar)),
    ]
    let text = AgendaText.format(day: day, events: events, calendar: calendar, use24Hour: true)
    #expect(text == """
    Tuesday 15 December
    • All day — Offsite
    • 09:30–09:45 — Standup
    • 10:00–11:00 — Planning
    """)
    #expect(AgendaText.format(day: TestCalendars.date(2026, 12, 20, calendar: calendar), events: events, calendar: calendar, use24Hour: true).hasSuffix("No meetings"))
}
