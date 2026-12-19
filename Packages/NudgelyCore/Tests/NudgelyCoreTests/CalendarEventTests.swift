import Foundation
import Testing
@testable import NudgelyCore

@Test func recurringOccurrencesStayDistinctWhenStartsDiffer() {
    let firstStart = Date(timeIntervalSince1970: 1_766_000_000)
    let secondStart = Date(timeIntervalSince1970: 1_766_086_400)
    let first = makeEvent(id: "series-1|1766000000", start: firstStart)
    let second = makeEvent(id: "series-1|1766086400", start: secondStart)

    #expect(first.id != second.id)
    #expect(first.eventIdentifier == second.eventIdentifier)
    #expect(first != second)
    #expect(Set([first, second]).count == 2)
}

private func makeEvent(id: String, start: Date) -> CalendarEvent {
    CalendarEvent(
        id: id,
        eventIdentifier: "series-1",
        title: "Standup",
        start: start,
        end: start.addingTimeInterval(15 * 60),
        isAllDay: false,
        calendarID: "cal-work",
        calendarColorHex: "5B8DEF",
        location: nil,
        notes: nil,
        url: nil,
        myStatus: .accepted,
        hasAttendees: true
    )
}
