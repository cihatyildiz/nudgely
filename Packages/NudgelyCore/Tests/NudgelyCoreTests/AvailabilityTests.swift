import Foundation
import Testing
@testable import NudgelyCore

private let hours = WorkingHours()

@Test func freeSlotsClipWorkingHoursAndStartTodayOnTheNextQuarter() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 10, 7, calendar: calendar)
    let end = TestCalendars.date(2026, 12, 16, calendar: calendar)
    let early = sampleEvent(
        id: "early",
        start: TestCalendars.date(2026, 12, 15, 8, 0, calendar: calendar),
        end: TestCalendars.date(2026, 12, 15, 9, 30, calendar: calendar)
    )
    let late = sampleEvent(
        id: "late",
        start: TestCalendars.date(2026, 12, 15, 16, 30, calendar: calendar),
        end: TestCalendars.date(2026, 12, 15, 18, 0, calendar: calendar)
    )
    let slots = AvailabilityFinder.freeSlots(
        events: [early, late],
        from: now,
        through: end,
        now: now,
        hours: hours,
        calendar: calendar
    )
    #expect(slots.count == 1)
    #expect(slots[0].start == TestCalendars.date(2026, 12, 15, 10, 15, calendar: calendar))
    #expect(slots[0].end == TestCalendars.date(2026, 12, 15, 16, 30, calendar: calendar))
}

@Test func freeSlotsMergeOverlapsAndDropShortGaps() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 8, 0, calendar: calendar)
    let day = TestCalendars.date(2026, 12, 16, calendar: calendar)
    let events = [
        sampleEvent(id: "a", start: TestCalendars.date(2026, 12, 15, 9, 0, calendar: calendar), end: TestCalendars.date(2026, 12, 15, 11, 0, calendar: calendar)),
        sampleEvent(id: "b", start: TestCalendars.date(2026, 12, 15, 10, 0, calendar: calendar), end: TestCalendars.date(2026, 12, 15, 12, 0, calendar: calendar)),
        sampleEvent(id: "c", start: TestCalendars.date(2026, 12, 15, 12, 20, calendar: calendar), end: TestCalendars.date(2026, 12, 15, 17, 0, calendar: calendar))
    ]
    let slots = AvailabilityFinder.freeSlots(events: events, from: now, through: day, now: now, hours: hours, calendar: calendar)
    #expect(slots.isEmpty)
}

@Test func bufferBackToBackAndAllDayOptions() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 8, 0, calendar: calendar)
    let through = TestCalendars.date(2026, 12, 16, calendar: calendar)
    let meeting = sampleEvent(
        id: "m",
        start: TestCalendars.date(2026, 12, 15, 10, 0, calendar: calendar),
        end: TestCalendars.date(2026, 12, 15, 11, 0, calendar: calendar)
    )
    var buffered = hours
    buffered.buffer = 15 * 60
    let slots = AvailabilityFinder.freeSlots(events: [meeting], from: now, through: through, now: now, hours: buffered, calendar: calendar)
    #expect(slots.map(\.start).contains(TestCalendars.date(2026, 12, 15, 9, 0, calendar: calendar)))
    #expect(slots.contains { $0.end == TestCalendars.date(2026, 12, 15, 9, 45, calendar: calendar) })
    #expect(slots.contains { $0.start == TestCalendars.date(2026, 12, 15, 11, 15, calendar: calendar) })

    let packed = [
        sampleEvent(id: "1", start: TestCalendars.date(2026, 12, 15, 9, 0, calendar: calendar), end: TestCalendars.date(2026, 12, 15, 12, 0, calendar: calendar)),
        sampleEvent(id: "2", start: TestCalendars.date(2026, 12, 15, 12, 0, calendar: calendar), end: TestCalendars.date(2026, 12, 15, 15, 0, calendar: calendar)),
        sampleEvent(id: "3", start: TestCalendars.date(2026, 12, 15, 15, 0, calendar: calendar), end: TestCalendars.date(2026, 12, 15, 17, 0, calendar: calendar))
    ]
    #expect(AvailabilityFinder.freeSlots(events: packed, from: now, through: through, now: now, hours: hours, calendar: calendar).isEmpty)

    let allDay = sampleEvent(
        id: "day",
        start: TestCalendars.date(2026, 12, 15, calendar: calendar),
        end: TestCalendars.date(2026, 12, 16, calendar: calendar),
        isAllDay: true
    )
    let open = AvailabilityFinder.freeSlots(events: [allDay], from: now, through: through, now: now, hours: hours, calendar: calendar)
    #expect(open.count == 1)
    var blocking = hours
    blocking.allDayBlocks = true
    let closed = AvailabilityFinder.freeSlots(events: [allDay], from: now, through: through, now: now, hours: blocking, calendar: calendar)
    #expect(closed.isEmpty)
}

@Test func tentativeDeclinedAndMultiDayBusyTime() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 8, 0, calendar: calendar)
    let through = TestCalendars.date(2026, 12, 16, calendar: calendar)
    let tentative = sampleEvent(
        id: "maybe",
        start: TestCalendars.date(2026, 12, 15, 9, 0, calendar: calendar),
        end: TestCalendars.date(2026, 12, 15, 17, 0, calendar: calendar),
        status: .tentative
    )
    var ignoreTentative = hours
    ignoreTentative.tentativeAsBusy = false
    #expect(!AvailabilityFinder.freeSlots(events: [tentative], from: now, through: through, now: now, hours: ignoreTentative, calendar: calendar).isEmpty)
    #expect(AvailabilityFinder.freeSlots(events: [tentative], from: now, through: through, now: now, hours: hours, calendar: calendar).isEmpty)

    let declined = sampleEvent(
        id: "no",
        start: TestCalendars.date(2026, 12, 15, 9, 0, calendar: calendar),
        end: TestCalendars.date(2026, 12, 15, 17, 0, calendar: calendar),
        status: .declined
    )
    #expect(AvailabilityFinder.freeSlots(events: [declined], from: now, through: through, now: now, hours: hours, calendar: calendar).count == 1)

    let overnight = sampleEvent(
        id: "night",
        start: TestCalendars.date(2026, 12, 14, 22, 0, calendar: calendar),
        end: TestCalendars.date(2026, 12, 15, 11, 0, calendar: calendar)
    )
    let slots = AvailabilityFinder.freeSlots(events: [overnight], from: now, through: through, now: now, hours: hours, calendar: calendar)
    #expect(slots.first?.start == TestCalendars.date(2026, 12, 15, 11, 0, calendar: calendar))
}

@Test func dayHealthCountsMeetingsFreeTimeAndBackToBackRuns() {
    let calendar = TestCalendars.istanbul
    let day = TestCalendars.date(2026, 12, 15, 12, 0, calendar: calendar)
    let chain = [
        sampleEvent(id: "a", start: TestCalendars.date(2026, 12, 15, 9, 0, calendar: calendar), end: TestCalendars.date(2026, 12, 15, 10, 0, calendar: calendar)),
        sampleEvent(id: "b", start: TestCalendars.date(2026, 12, 15, 10, 0, calendar: calendar), end: TestCalendars.date(2026, 12, 15, 10, 30, calendar: calendar)),
        sampleEvent(id: "c", start: TestCalendars.date(2026, 12, 15, 10, 34, calendar: calendar), end: TestCalendars.date(2026, 12, 15, 11, 0, calendar: calendar)),
        sampleEvent(id: "gap", start: TestCalendars.date(2026, 12, 15, 13, 0, calendar: calendar), end: TestCalendars.date(2026, 12, 15, 14, 0, calendar: calendar))
    ]
    let health = DayHealthCalculator.evaluate(events: chain, day: day, hours: hours, calendar: calendar)
    #expect(health.meetingCount == 4)
    #expect(health.backToBackCount == 3)
    #expect(health.freeTime == 5 * 3600 + 4 * 60)
    #expect(health.summary == "4 meetings · 5h 4m free · ⚠︎ 3 back-to-back")

    let exact = [
        sampleEvent(id: "a", start: TestCalendars.date(2026, 12, 15, 9, 0, calendar: calendar), end: TestCalendars.date(2026, 12, 15, 10, 0, calendar: calendar)),
        sampleEvent(id: "b", start: TestCalendars.date(2026, 12, 15, 10, 5, calendar: calendar), end: TestCalendars.date(2026, 12, 15, 11, 0, calendar: calendar))
    ]
    #expect(DayHealthCalculator.evaluate(events: exact, day: day, hours: hours, calendar: calendar).backToBackCount == 0)

    let allDay = sampleEvent(
        id: "all",
        start: TestCalendars.date(2026, 12, 15, calendar: calendar),
        end: TestCalendars.date(2026, 12, 16, calendar: calendar),
        isAllDay: true
    )
    let onlyAllDay = DayHealthCalculator.evaluate(events: [allDay], day: day, hours: hours, calendar: calendar)
    #expect(onlyAllDay.meetingCount == 0)
    #expect(onlyAllDay.freeTime == 8 * 3600)
    #expect(onlyAllDay.summary == "0 meetings · 8h free")
}

@Test func availabilityTextRespectsLocaleHourCycleAndSecondaryZone() {
    let istanbul = TestCalendars.istanbul
    let morning = TimeSlot(
        start: TestCalendars.date(2026, 12, 15, 10, 0, calendar: istanbul),
        end: TestCalendars.date(2026, 12, 15, 11, 30, calendar: istanbul)
    )
    let afternoon = TimeSlot(
        start: TestCalendars.date(2026, 12, 15, 14, 0, calendar: istanbul),
        end: TestCalendars.date(2026, 12, 15, 16, 0, calendar: istanbul)
    )
    let gb = AvailabilityFormatter.format(
        slots: [afternoon, morning],
        timeZone: istanbul.timeZone,
        calendar: istanbul,
        use24Hour: true
    )
    #expect(gb.contains("I'm free:"))
    #expect(gb.contains("Tue 15 Dec: 10:00–11:30, 14:00–16:00"))
    #expect(gb.contains("(times in GMT+3, Istanbul)"))

    var unitedStates = istanbul
    unitedStates.locale = Locale(identifier: "en_US")
    let us = AvailabilityFormatter.format(
        slots: [morning],
        timeZone: unitedStates.timeZone,
        calendar: unitedStates,
        use24Hour: false
    )
    #expect(us.contains("10:00"))
    #expect(us.contains("AM"))
    #expect(us.contains("11:30"))

    let evening = TimeSlot(
        start: TestCalendars.date(2026, 12, 15, 17, 0, calendar: TestCalendars.newYork),
        end: TestCalendars.date(2026, 12, 15, 18, 0, calendar: TestCalendars.newYork)
    )
    let converted = AvailabilityFormatter.format(
        slots: [evening],
        timeZone: TestCalendars.newYork.timeZone,
        secondaryTimeZone: istanbul.timeZone,
        calendar: TestCalendars.newYork,
        use24Hour: true
    )
    #expect(converted.contains("→ Wed 01:00–02:00"))
    #expect(converted.contains("New York"))
}

@Test func clockOverrideWinsOverTheLocaleHourCycle() {
    var unitedStates = TestCalendars.istanbul
    unitedStates.locale = Locale(identifier: "en_US")
    var turkey = TestCalendars.istanbul
    turkey.locale = Locale(identifier: "tr_TR")
    let afternoon = TestCalendars.date(2026, 12, 15, 14, 5, calendar: TestCalendars.istanbul)

    // 24-hour on a 12-hour locale, and 12-hour on a 24-hour locale.
    #expect(ClockFormat.string(afternoon, calendar: unitedStates, use24Hour: true) == "14:05")
    // Forced 24-hour time keeps the leading zero.
    let early = TestCalendars.date(2026, 12, 15, 2, 30, calendar: TestCalendars.istanbul)
    #expect(ClockFormat.string(early, calendar: unitedStates, use24Hour: true) == "02:30")
    #expect(ClockFormat.string(early, calendar: TestCalendars.istanbul, use24Hour: true) == "02:30")
    let twelve = ClockFormat.string(afternoon, calendar: turkey, use24Hour: false)
    #expect(twelve.contains("2:05"))
    #expect(!twelve.contains("14"))
    // No override keeps the locale's own choice.
    #expect(ClockFormat.string(afternoon, calendar: turkey, use24Hour: nil) == "14:05")
    #expect(ClockFormat.string(afternoon, calendar: unitedStates, use24Hour: nil).contains("PM"))

    let slot = TimeSlot(start: afternoon, end: afternoon.addingTimeInterval(55 * 60))
    let copied = AvailabilityFormatter.format(slots: [slot], timeZone: unitedStates.timeZone, calendar: unitedStates, use24Hour: true)
    #expect(copied.contains("14:05–15:00"))
}


@Test func aWorkdayEndingAtMidnightStillHasFreeTime() throws {
    let calendar = TestCalendars.istanbul
    let monday = TestCalendars.date(2026, 12, 21, calendar: calendar)
    let hours = WorkingHours(startHour: 18, endHour: 24, endMinute: 0)
    let slots = AvailabilityFinder.freeSlots(
        events: [],
        from: monday,
        through: calendar.date(byAdding: .day, value: 1, to: monday)!,
        now: TestCalendars.date(2026, 12, 20, 12, 0, calendar: calendar),
        hours: hours,
        calendar: calendar
    )
    let slot = try #require(slots.first)
    #expect(slot.start == TestCalendars.date(2026, 12, 21, 18, 0, calendar: calendar))
    #expect(slot.end == TestCalendars.date(2026, 12, 22, 0, 0, calendar: calendar))
}

@Test func overlappingMeetingsAreFlaggedApartFromBackToBack() {
    let calendar = TestCalendars.istanbul
    let day = TestCalendars.date(2026, 12, 15, 12, 0, calendar: calendar)
    let planning = sampleEvent(id: "plan", start: TestCalendars.date(2026, 12, 15, 10, 0, calendar: calendar), end: TestCalendars.date(2026, 12, 15, 11, 0, calendar: calendar))
    let review = sampleEvent(id: "review", start: TestCalendars.date(2026, 12, 15, 10, 30, calendar: calendar), end: TestCalendars.date(2026, 12, 15, 11, 30, calendar: calendar))
    let next = sampleEvent(id: "next", start: TestCalendars.date(2026, 12, 15, 11, 30, calendar: calendar), end: TestCalendars.date(2026, 12, 15, 12, 0, calendar: calendar))
    let declined = sampleEvent(id: "no", start: TestCalendars.date(2026, 12, 15, 10, 0, calendar: calendar), end: TestCalendars.date(2026, 12, 15, 12, 0, calendar: calendar), status: .declined)

    #expect(EventOverlaps.ids(in: [planning, review, next, declined]) == ["plan", "review"])

    let health = DayHealthCalculator.evaluate(events: [planning, review, next], day: day, hours: WorkingHours(), calendar: calendar)
    #expect(health.overlapCount == 2)
    #expect(health.backToBackCount == 2)
    #expect(health.summary == "3 meetings · 6h free · ⚠︎ 2 overlapping · 2 back-to-back")
}
