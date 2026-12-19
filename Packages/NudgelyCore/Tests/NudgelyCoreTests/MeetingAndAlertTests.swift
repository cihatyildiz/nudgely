import Foundation
import Testing
@testable import NudgelyCore

struct LinkFixture: Sendable {
    var name: String
    var url: String?
    var location: String?
    var notes: String?
    var extra: [String] = []
    var primary: String?
    var secondaryHosts: [String] = []
}

@Test(arguments: linkFixtures)
func detectsMeetingLinks(_ fixture: LinkFixture) {
    let detected = MeetingLinkDetector.detect(
        url: fixture.url.flatMap(URL.init(string:)),
        location: fixture.location,
        notes: fixture.notes,
        extraDomains: fixture.extra
    )
    #expect(detected.primary?.url.absoluteString == fixture.primary, "\(fixture.name)")
    let hosts = detected.secondary.map { link -> String in
        if case .other(let host) = link.service { return host }
        return String(describing: link.service)
    }
    #expect(hosts == fixture.secondaryHosts, "\(fixture.name)")
}

private let linkFixtures: [LinkFixture] = [
    LinkFixture(name: "zoom url", url: "https://zoom.us/j/123456789", primary: "https://zoom.us/j/123456789"),
    LinkFixture(name: "zoom pwd", url: "https://zoom.us/j/123456789?pwd=abcDEF", primary: "https://zoom.us/j/123456789?pwd=abcDEF"),
    LinkFixture(name: "zoom vanity", location: "https://acme.zoom.us/my/jane", primary: "https://acme.zoom.us/my/jane"),
    LinkFixture(name: "zoommtg", notes: "zoommtg://zoom.us/join?confno=123&pwd=abc", primary: "zoommtg://zoom.us/join?confno=123&pwd=abc"),
    LinkFixture(name: "zoomus", notes: "Open <zoomus://zoom.us/join?confno=123>", primary: "zoomus://zoom.us/join?confno=123"),
    LinkFixture(name: "meet", url: "https://meet.google.com/abc-defg-hij", primary: "https://meet.google.com/abc-defg-hij"),
    LinkFixture(
        name: "meet dial in",
        notes: "Join: https://meet.google.com/abc-defg-hij\nOr dial: (US) +1 234-555-7890 PIN: 123456#",
        primary: "https://meet.google.com/abc-defg-hij"
    ),
    LinkFixture(
        name: "teams",
        notes: "https://teams.microsoft.com/l/meetup-join/19%3Ameeting_abc%40thread.v2/0?context=%7B%22Tid%22%3A%22x%22%7D",
        primary: "https://teams.microsoft.com/l/meetup-join/19%3Ameeting_abc%40thread.v2/0?context=%7B%22Tid%22%3A%22x%22%7D"
    ),
    LinkFixture(name: "teams live", location: "https://teams.live.com/meet/938172", primary: "https://teams.live.com/meet/938172"),
    LinkFixture(name: "webex j", notes: "https://acme.webex.com/acme/j.php?MTID=abc123", primary: "https://acme.webex.com/acme/j.php?MTID=abc123"),
    LinkFixture(name: "webex meet", notes: "https://acme.webex.com/meet/jane", primary: "https://acme.webex.com/meet/jane"),
    LinkFixture(name: "angles", notes: "Join <https://zoom.us/j/999?pwd=keep>", primary: "https://zoom.us/j/999?pwd=keep"),
    LinkFixture(name: "html", notes: "<a href=\"https://meet.google.com/xyz-abcd-efg\">Meet</a>", primary: "https://meet.google.com/xyz-abcd-efg"),
    LinkFixture(
        name: "safelink",
        notes: "https://nam.safelinks.protection.outlook.com/?url=https%3A%2F%2Fzoom.us%2Fj%2F123%3Fpwd%3Dabc&data=05",
        primary: "https://zoom.us/j/123?pwd=abc"
    ),
    LinkFixture(name: "custom domain", notes: "https://meet.acme.com/room/1", extra: ["meet.acme.com"], primary: "https://meet.acme.com/room/1"),
    LinkFixture(name: "none", notes: "See you in the office. PIN 1234"),
    LinkFixture(
        name: "doc loses to zoom",
        notes: "Agenda https://docs.google.com/document/d/1 and https://zoom.us/j/555?pwd=z",
        primary: "https://zoom.us/j/555?pwd=z",
        secondaryHosts: ["docs.google.com"]
    ),
    LinkFixture(
        name: "location before notes",
        location: "https://zoom.us/j/42",
        notes: "https://meet.google.com/aaa-bbbb-ccc",
        primary: "https://zoom.us/j/42",
        secondaryHosts: ["googleMeet"]
    ),
    LinkFixture(name: "github only", notes: "https://github.com/acme/repo/pull/1", secondaryHosts: ["github.com"]),
    LinkFixture(name: "notion", url: "https://www.notion.so/acme/Notes", secondaryHosts: ["www.notion.so"]),
    LinkFixture(name: "figma with teams", notes: "https://www.figma.com/file/abc https://teams.live.com/meet/1", primary: "https://teams.live.com/meet/1", secondaryHosts: ["www.figma.com"]),
    LinkFixture(name: "sentence punctuation", notes: "Link: https://zoom.us/j/777.", primary: "https://zoom.us/j/777"),
    LinkFixture(name: "url field beats a later doc", url: "https://meet.google.com/abc-defg-hij", notes: "https://github.com/acme/app", primary: "https://meet.google.com/abc-defg-hij", secondaryHosts: ["github.com"]),
    LinkFixture(name: "teams short link", url: "https://teams.microsoft.com/meet/2345678901234?p=AbCdEf", primary: "https://teams.microsoft.com/meet/2345678901234?p=AbCdEf"),
    LinkFixture(name: "google redirect", notes: "Join: https://www.google.com/url?q=https://zoom.us/j/555%3Fpwd%3Dxyz&sa=D&ust=1", primary: "https://zoom.us/j/555?pwd=xyz"),
    LinkFixture(name: "zoom webinar", location: "https://acme.zoom.us/w/98765?tk=abc", primary: "https://acme.zoom.us/w/98765?tk=abc"),
    LinkFixture(name: "zoomgov", url: "https://agency.zoomgov.com/j/1612345678", primary: "https://agency.zoomgov.com/j/1612345678"),
]

@Test func alertSchedulerAppliesLeadLinksAndSkips() {
    let calendar = TestCalendars.istanbul
    let now = TestCalendars.date(2026, 12, 15, 10, 0, calendar: calendar)
    let soon = sampleEvent(
        id: "soon",
        start: now.addingTimeInterval(10 * 60),
        url: "https://zoom.us/j/1"
    )
    let noLink = sampleEvent(id: "plain", start: now.addingTimeInterval(10 * 60))
    let declined = sampleEvent(id: "declined", start: now.addingTimeInterval(10 * 60), url: "https://zoom.us/j/2", status: .declined)
    let allDay = sampleEvent(
        id: "all",
        start: TestCalendars.date(2026, 12, 15, calendar: calendar),
        end: TestCalendars.date(2026, 12, 16, calendar: calendar),
        isAllDay: true,
        url: "https://zoom.us/j/3"
    )
    let excluded = sampleEvent(id: "hidden", start: now.addingTimeInterval(20 * 60), calendarID: "personal", url: "https://zoom.us/j/4")
    let started = sampleEvent(id: "started", start: now.addingTimeInterval(-5 * 60), end: now.addingTimeInterval(20 * 60), url: "https://zoom.us/j/5")
    let insideLead = sampleEvent(id: "inside", start: now.addingTimeInterval(30), url: "https://zoom.us/j/6")
    let second = sampleEvent(
        id: OccurrenceID.make(externalIdentifier: "stand", start: now.addingTimeInterval(3600)),
        start: now.addingTimeInterval(3600),
        url: "https://zoom.us/j/7"
    )
    let settings = AlertScheduleSettings(enabled: true, lead: 60, linksOnly: true, excludedCalendarIDs: ["personal"])
    let alerts = AlertScheduler.schedule(
        events: [soon, noLink, declined, allDay, excluded, started, insideLead, second],
        now: now,
        settings: settings,
        alreadyHandled: ["soon"]
    )
    #expect(alerts.map(\.eventID) == ["inside", second.id])
    #expect(alerts[0].fireDate == now)
    #expect(alerts[1].fireDate == second.start.addingTimeInterval(-60))

    let snoozed = AlertScheduler.schedule(
        events: [started],
        now: now,
        settings: settings,
        alreadyHandled: [],
        snoozes: [SnoozeRequest(eventID: "started", until: now.addingTimeInterval(5 * 60))]
    )
    #expect(snoozed.first?.fireDate == now.addingTimeInterval(5 * 60))

    let off = AlertScheduleSettings(enabled: false, lead: 60, linksOnly: false, excludedCalendarIDs: [])
    #expect(AlertScheduler.schedule(events: [noLink], now: now, settings: off, alreadyHandled: []).isEmpty)

    let anyEvent = AlertScheduleSettings(enabled: true, lead: 120, linksOnly: false, excludedCalendarIDs: [])
    let plain = AlertScheduler.schedule(events: [noLink], now: now, settings: anyEvent, alreadyHandled: [])
    #expect(plain.first?.fireDate == noLink.start.addingTimeInterval(-120))
}

@Test func handledAlertSurvivesMidnightUntilTheMeetingIsOver() throws {
    let calendar = TestCalendars.istanbul
    let start = TestCalendars.date(2026, 12, 16, 0, 5, calendar: calendar)
    let meeting = sampleEvent(id: "late", start: start, url: "https://zoom.us/j/9")
    let settings = AlertScheduleSettings(enabled: true, lead: 10 * 60, linksOnly: true, excludedCalendarIDs: [])

    // Shown at 23:55, ten minutes before a 00:05 meeting.
    var log = HandledAlertLog()
    log.record(meeting.id, eventEnd: meeting.end)

    // Midnight passes (or the Mac wakes just after it): the alert must not come back.
    let midnight = TestCalendars.date(2026, 12, 16, 0, 0, calendar: calendar)
    #expect(log.prune(now: midnight) == false)
    let afterMidnight = AlertScheduler.schedule(
        events: [meeting], now: midnight, settings: settings,
        alreadyHandled: log.ids, snoozes: [], extraDomains: []
    )
    #expect(afterMidnight.isEmpty)

    // Survives a save and reload.
    let decoded = try JSONDecoder().decode(HandledAlertLog.self, from: JSONEncoder().encode(log))
    #expect(decoded == log)

    // Once the meeting is well over, the entry is dropped.
    #expect(log.prune(now: meeting.end.addingTimeInterval(HandledAlertLog.margin + 1)) == true)
    #expect(!log.contains(meeting.id))
}
