import Foundation
import Testing
@testable import NudgelyCore

private let calendar = TestCalendars.istanbul
private func at(_ hour: Int, _ minute: Int = 0, day: Int = 15) -> Date {
    TestCalendars.date(2026, 12, day, hour, minute, calendar: calendar)
}

@Test func focusCommandsAreRecognised() {
    let now = at(10, 7)
    #expect(FocusCommand.parse("focus", now: now, calendar: calendar) == .standard)
    #expect(FocusCommand.parse("Start focus", now: now, calendar: calendar) == .standard)
    #expect(FocusCommand.parse("focus 25", now: now, calendar: calendar) == .minutes(25))
    #expect(FocusCommand.parse("focus for 45 min", now: now, calendar: calendar) == .minutes(45))
    #expect(FocusCommand.parse("focus 1.5h", now: now, calendar: calendar) == .minutes(90))
    #expect(FocusCommand.parse("just 5", now: now, calendar: calendar) == .minutes(5))
    #expect(FocusCommand.parse("focus until 3pm", now: now, calendar: calendar) == .until(at(15)))
    #expect(FocusCommand.parse("focus until 11:30", now: now, calendar: calendar) == .until(at(11, 30)))
    #expect(FocusCommand.parse("focus until 3", now: now, calendar: calendar) == .until(at(15)))
    #expect(FocusCommand.parse("focus until standup", now: now, calendar: calendar) == .untilEvent("standup"))
    #expect(FocusCommand.parse("focus group meeting tomorrow", now: now, calendar: calendar) == nil)
    #expect(FocusCommand.parse("planning", now: now, calendar: calendar) == nil)
}

@Test func focusSessionsFitBeforeTheNextMeeting() {
    let now = at(10, 7)
    let standup = sampleEvent(id: "stand", title: "Standup", start: at(11), end: at(11, 15))
    let review = sampleEvent(id: "review", title: "Design review", start: at(14), end: at(15))
    let declined = sampleEvent(id: "no", title: "Skipped", start: at(10, 30), status: .declined)
    let events = [review, standup, declined]
    func plan(_ request: FocusRequest) -> FocusPlanResult {
        FocusPlanner.plan(request, now: now, events: events, defaultMinutes: 25, buffer: 5 * 60, calendar: calendar)
    }

    // Default length when it fits; declined meetings don't count.
    #expect(plan(.standard) == .plan(FocusPlan(start: now, end: at(10, 32), limitedBy: nil)))
    // Too long: stops 5 min before Standup and says why.
    #expect(plan(.minutes(90)) == .plan(FocusPlan(start: now, end: at(10, 55), limitedBy: "Standup")))
    // Until a named meeting, matched by the start of its title.
    #expect(plan(.untilEvent("standup")) == .plan(FocusPlan(start: now, end: at(10, 55), limitedBy: "Standup")))
    // Until a later meeting still stops before the one in between.
    #expect(plan(.untilEvent("design")) == .plan(FocusPlan(start: now, end: at(10, 55), limitedBy: "Standup")))
    #expect(plan(.untilEvent("retro")) == .notFound("retro"))
    #expect(plan(.until(at(10, 40))) == .plan(FocusPlan(start: now, end: at(10, 40), limitedBy: nil)))

    // Three minutes before a meeting there's no room.
    let late = at(10, 52)
    let squeezed = FocusPlanner.plan(.standard, now: late, events: events, defaultMinutes: 25, buffer: 5 * 60, calendar: calendar)
    #expect(squeezed == .noRoom(nextTitle: "Standup", minutesLeft: 8))

    // With no meetings left, the default length stands.
    let evening = FocusPlanner.plan(.minutes(45), now: at(18), events: events, defaultMinutes: 25, buffer: 5 * 60, calendar: calendar)
    #expect(evening == .plan(FocusPlan(start: at(18), end: at(18, 45), limitedBy: nil)))
}

@Test func freeGapsSitBetweenTodaysMeetings() {
    let now = at(9, 50)
    let events = [
        sampleEvent(id: "a", start: at(10), end: at(10, 30)),
        sampleEvent(id: "b", start: at(10, 40), end: at(11)),
        sampleEvent(id: "c", start: at(13), end: at(13, 30)),
        sampleEvent(id: "tomorrow", start: at(9, day: 16)),
        sampleEvent(id: "all", start: at(0), end: at(0, day: 16), isAllDay: true),
    ]
    // 9:50–10:00 and 10:30–10:40 are under 15 minutes; 11:00–13:00 is a gap.
    #expect(FreeGaps.today(events: events, now: now, calendar: calendar) == [TimeSlot(start: at(11), end: at(13))])
    // Mid-meeting, the gap starts when the meeting ends.
    #expect(FreeGaps.today(events: events, now: at(10, 15), calendar: calendar, minimum: 5 * 60).first == TimeSlot(start: at(10, 30), end: at(10, 40)))
}

@Test func nudgesWrapUpOrSayWhenToLeave() {
    let now = at(10, 0)
    let standup = sampleEvent(id: "stand", title: "Standup", start: at(10, 30))
    let lunch = sampleEvent(id: "lunch", title: "Lunch", start: at(12, 30), location: "Cafe")
    let soon = sampleEvent(id: "soon", title: "Soon", start: at(10, 3))
    let declined = sampleEvent(id: "no", start: at(11), status: .declined)
    let excluded = sampleEvent(id: "hidden", start: at(11), calendarID: "personal")
    let settings = NudgeSettings(wrapUp: true, excludedCalendarIDs: ["personal"], travelMinutes: ["series-lunch": 20])

    let nudges = NudgeScheduler.schedule(events: [lunch, standup, soon, declined, excluded], now: now, settings: settings, handled: [])
    #expect(nudges.map(\.key) == ["wrapUp:soon", "wrapUp:stand", "leaveSoon:lunch", "leaveNow:lunch"])
    // "Soon" was due for its wrap-up 2 minutes ago and starts in 3: it fires now instead of being lost.
    #expect(nudges.first?.fireDate == now)
    #expect(nudges[1].fireDate == at(10, 25))
    #expect(nudges[2].fireDate == at(12, 5))
    #expect(nudges[3].fireDate == at(12, 10))

    // A minute before the meeting the alert takes over, so the wrap-up is dropped.
    #expect(NudgeScheduler.schedule(events: [soon], now: at(10, 2, day: 15).addingTimeInterval(1), settings: settings, handled: []).isEmpty)
    let shown = NudgeScheduler.schedule(events: [standup], now: now, settings: settings, handled: ["wrapUp:stand"])
    #expect(shown.isEmpty)
    let off = NudgeScheduler.schedule(events: [standup], now: now, settings: NudgeSettings(wrapUp: false), handled: [])
    #expect(off.isEmpty)
    #expect(NudgeScheduler.message(for: .wrapUp, title: "Standup", minutes: 5) == "Wrap up · Standup in 5 min")
}
