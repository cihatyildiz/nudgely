import Foundation

public enum QuickAddMode: Equatable, Sendable {
    case event
    case reminder
}

public enum QuickAddRecurrence: Equatable, Sendable {
    case daily
    case weekdays
    case weekly
    case monthly
    case weeklyOn(weekday: Int)
}

public struct ParsedToken: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case date
        case time
        case duration
        case range
        case recurrence
        case location
        case calendar
    }

    public var kind: Kind
    /// Character offsets into the original input.
    public var start: Int
    public var end: Int

    public init(kind: Kind, start: Int, end: Int) {
        self.kind = kind
        self.start = start
        self.end = end
    }
}

public struct ParsedQuickAdd: Equatable, Sendable {
    public var mode: QuickAddMode
    public var title: String
    public var start: Date?
    public var end: Date?
    public var isAllDay: Bool
    public var recurrence: QuickAddRecurrence?
    public var location: String?
    public var calendarHint: String?
    public var tokens: [ParsedToken]
    /// The user typed a day, weekday, or relative date.
    public var specifiesDate: Bool
    /// The user typed a clock time, range, noon, or midnight.
    public var specifiesTime: Bool

    public init(
        mode: QuickAddMode,
        title: String,
        start: Date?,
        end: Date?,
        isAllDay: Bool,
        recurrence: QuickAddRecurrence?,
        location: String?,
        calendarHint: String?,
        tokens: [ParsedToken],
        specifiesDate: Bool,
        specifiesTime: Bool
    ) {
        self.mode = mode
        self.title = title
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
        self.recurrence = recurrence
        self.location = location
        self.calendarHint = calendarHint
        self.tokens = tokens
        self.specifiesDate = specifiesDate
        self.specifiesTime = specifiesTime
    }
}

public enum QuickAddParser {
    /// Rules worth knowing:
    /// - Title is whatever is left after recognised tokens.
    /// - "for" is a duration only when a number and a unit follow it. "at" is a time only when a clock follows it and the next word is not ordinary prose.
    /// - A bare hour ("at 5") is the soonest of AM/PM still ahead today. On a later day it means PM.
    /// - No date and no time, in event mode, means today at the next half hour for 30 minutes.
    /// - A named weekday is the soonest one, including today. "next tuesday" skips today when today is that weekday, otherwise it is the soonest upcoming one.
    /// - A clock time that has already passed rolls forward: one day for a plain time, a week for a weekday, or the next weekday for "every weekday". An explicit date such as "today" or "dec 24" does not roll.
    /// - Reminder mode leaves the due date empty when the text has no date and no time.
    public static func parse(
        _ input: String,
        now: Date,
        calendar: Calendar,
        mode: QuickAddMode = .event
    ) -> ParsedQuickAdd {
        let claims = Tokenizer.claims(in: input, calendar: calendar)
        let title = Tokenizer.title(in: input, claims: claims)
        let resolved = Resolver.resolve(claims: claims, now: now, calendar: calendar, mode: mode)
        let tokens = claims.map { claim in
            ParsedToken(
                kind: claim.kind,
                start: input.distance(from: input.startIndex, to: claim.range.lowerBound),
                end: input.distance(from: input.startIndex, to: claim.range.upperBound)
            )
        }.sorted { $0.start < $1.start }
        return ParsedQuickAdd(
            mode: mode,
            title: title,
            start: resolved.start,
            end: resolved.end,
            isAllDay: resolved.isAllDay,
            recurrence: resolved.recurrence,
            location: resolved.location,
            calendarHint: resolved.calendarHint,
            tokens: tokens,
            specifiesDate: resolved.specifiesDate,
            specifiesTime: resolved.specifiesTime
        )
    }
}

private struct Claim {
    var kind: ParsedToken.Kind
    var range: Range<String.Index>
    var payload: Payload
}

private enum Payload {
    case recurrence(QuickAddRecurrence)
    case duration(TimeInterval)
    case range(start: ClockMark, end: ClockMark)
    case date(DateIntent)
    case time(ClockMark)
    case calendar(String)
    case location(String)
    case allDay
}

private enum DateIntent {
    case today
    case tomorrow
    case inDays(Int)
    case weekday(Int, next: Bool)
    case monthDay(month: Int, day: Int, year: Int?)
}

private struct ClockMark {
    enum Style {
        case fixed(hour: Int, minute: Int)
        case ambiguous(hour: Int, minute: Int)
        case noon
        case midnight
    }

    var style: Style
}

private enum Tokenizer {
    static func claims(in text: String, calendar: Calendar) -> [Claim] {
        var claims: [Claim] = []
        func take(_ matches: [(Range<String.Index>, Payload)], kind: ParsedToken.Kind) {
            for (range, payload) in matches where !claims.contains(where: { $0.range.overlaps(range) }) {
                claims.append(Claim(kind: kind, range: range, payload: payload))
            }
        }

        take(recurrences(in: text), kind: .recurrence)
        take(durations(in: text), kind: .duration)
        take(ranges(in: text, calendar: calendar), kind: .range)
        take(allDay(in: text), kind: .date)
        take(dates(in: text, calendar: calendar), kind: .date)
        take(times(in: text), kind: .time)
        take(calendars(in: text), kind: .calendar)
        take(locations(in: text, claims: claims), kind: .location)
        return claims.sorted { $0.range.lowerBound < $1.range.lowerBound }
    }

    static func title(in text: String, claims: [Claim]) -> String {
        var kept = ""
        var cursor = text.startIndex
        for claim in claims.sorted(by: { $0.range.lowerBound < $1.range.lowerBound }) {
            if claim.range.lowerBound > cursor {
                kept += text[cursor..<claim.range.lowerBound]
            }
            if claim.range.upperBound > cursor {
                cursor = claim.range.upperBound
            }
        }
        kept += text[cursor...]
        return kept.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static let weekdayWords: [(String, Int)] = [
        ("sunday", 1), ("monday", 2), ("tuesday", 3), ("wednesday", 4),
        ("thursday", 5), ("friday", 6), ("saturday", 7),
        ("sun", 1), ("mon", 2), ("tue", 3), ("tues", 3), ("wed", 4),
        ("thu", 5), ("thur", 5), ("thurs", 5), ("fri", 6), ("sat", 7)
    ]

    private static func recurrences(in text: String) -> [(Range<String.Index>, Payload)] {
        let names = weekdayWords.map(\.0).joined(separator: "|")
        let pattern = #"\b(every\s+weekdays?|every\s+day|every\s+(?:"# + names + #")|weekly|monthly)\b"#
        return search(pattern, in: text).compactMap { match in
            let phrase = match.groups.first?.lowercased() ?? ""
            let recurrence: QuickAddRecurrence
            if phrase.hasPrefix("every weekday") {
                recurrence = .weekdays
            } else if phrase == "every day" {
                recurrence = .daily
            } else if phrase == "weekly" || phrase == "monthly" {
                // "Weekly sync" and "Monthly review" name the meeting; "sync weekly" repeats it.
                let before = text[text.startIndex..<match.full.lowerBound]
                if before.allSatisfy(\.isWhitespace) && followedByProse(text, after: match.full.upperBound) { return nil }
                recurrence = phrase == "weekly" ? .weekly : .monthly
            } else if let weekday = weekday(in: phrase) {
                recurrence = .weeklyOn(weekday: weekday)
            } else {
                return nil
            }
            return (match.full, .recurrence(recurrence))
        }
    }

    private static func durations(in text: String) -> [(Range<String.Index>, Payload)] {
        let pattern = #"\bfor\s+(\d+(?:[.,]\d+)?)\s*(hours?|hrs?|h|minutes?|mins?|m)\b"#
        return search(pattern, in: text).compactMap { match in
            guard match.groups.count >= 2, let amount = Double(match.groups[0].replacingOccurrences(of: ",", with: ".")) else {
                return nil
            }
            let unit = match.groups[1].lowercased()
            let seconds: TimeInterval
            if unit.hasPrefix("h") {
                seconds = amount * 3600
            } else {
                seconds = amount * 60
            }
            return (match.full, .duration(seconds))
        }
    }

    private static func ranges(in text: String, calendar: Calendar) -> [(Range<String.Index>, Payload)] {
        let pattern = #"\b(?:(at|from)\s+)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\s*[-–—]\s*(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\b"#
        // "Read chapters 3-4" is not a time. A bare "N-M" is a range only after "at"/"from"
        // or next to a date ("tomorrow 10-12", "fri 2-4").
        let hasDate = !dates(in: text, calendar: calendar).isEmpty
        return search(pattern, in: text).compactMap { full in
            guard full.groups.count >= 7 else { return nil }
            let lead = full.groups[0]
            let match = TextMatch(full: full.full, groups: Array(full.groups.dropFirst()))
            let hasClock = !match.groups[1].isEmpty || !match.groups[2].isEmpty || !match.groups[4].isEmpty || !match.groups[5].isEmpty
            guard hasClock || !lead.isEmpty || hasDate else { return nil }
            guard let startHour = Int(match.groups[0]),
                  let endHour = Int(match.groups[3]),
                  startHour <= 23, endHour <= 23 else { return nil }
            let startMinute = Int(match.groups[1]) ?? 0
            let endMinute = Int(match.groups[4]) ?? 0
            let start = clock(hour: startHour, minute: startMinute, ampm: match.groups[2], hadColon: !match.groups[1].isEmpty)
            let end = clock(hour: endHour, minute: endMinute, ampm: match.groups[5], hadColon: !match.groups[4].isEmpty)
            return (match.full, .range(start: start, end: end))
        }
    }

    private static func allDay(in text: String) -> [(Range<String.Index>, Payload)] {
        search(#"\ball[\s-]?day\b"#, in: text).map { ($0.full, .allDay) }
    }

    private static func dates(in text: String, calendar: Calendar) -> [(Range<String.Index>, Payload)] {
        var found: [(Range<String.Index>, Payload)] = []
        let names = weekdayWords.map(\.0).joined(separator: "|")
        let months = monthNames.joined(separator: "|")

        for match in search(#"\bin\s+(\d+)\s+days?\b"#, in: text) {
            if let count = Int(match.groups.first ?? "") {
                found.append((match.full, .date(.inDays(count))))
            }
        }
        for match in search(#"\bnext\s+("# + names + #")\b"#, in: text) {
            if let weekday = weekday(in: match.groups.first ?? "") {
                found.append((match.full, .date(.weekday(weekday, next: true))))
            }
        }
        let monthDay = #"\b("# + months + #")\s+(\d{1,2})(?:st|nd|rd|th)?(?:\s*,?\s*(\d{4}))?\b"#
        for match in search(monthDay, in: text) {
            guard match.groups.count >= 2, let month = monthNumber(match.groups[0]), let day = Int(match.groups[1]), day <= 31 else { continue }
            let year = match.groups.count > 2 && !match.groups[2].isEmpty ? Int(match.groups[2]) : nil
            guard valid(month: month, day: day, year: year, calendar: calendar) else { continue }
            found.append((match.full, .date(.monthDay(month: month, day: day, year: year))))
        }
        let dayMonth = #"\b(\d{1,2})(?:st|nd|rd|th)?\s+("# + months + #")(?:\s*,?\s*(\d{4}))?\b"#
        for match in search(dayMonth, in: text) {
            guard match.groups.count >= 2, let day = Int(match.groups[0]), let month = monthNumber(match.groups[1]) else { continue }
            let year = match.groups.count > 2 && !match.groups[2].isEmpty ? Int(match.groups[2]) : nil
            guard valid(month: month, day: day, year: year, calendar: calendar) else { continue }
            found.append((match.full, .date(.monthDay(month: month, day: day, year: year))))
        }
        // "24/12" or "24.12.2026". A dotted pair without a year ("Release 1.5") is a version, not a date.
        let numeric = search(#"\b(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))?\b"#, in: text)
            + search(#"\b(\d{1,2})\.(\d{1,2})\.(\d{2,4})\b"#, in: text)
        for match in numeric {
            guard match.groups.count >= 2, let first = Int(match.groups[0]), let second = Int(match.groups[1]) else { continue }
            let year = match.groups.count > 2 && !match.groups[2].isEmpty ? Int(match.groups[2]) : nil
            let monthFirst = Self.monthFirst(calendar.locale ?? Locale(identifier: "en_US"))
            let month = monthFirst ? first : second
            let day = monthFirst ? second : first
            guard valid(month: month, day: day, year: year, calendar: calendar) else { continue }
            found.append((match.full, .date(.monthDay(month: month, day: day, year: year))))
        }
        for match in search(#"\b(today|tomorrow)\b"#, in: text) {
            let word = match.groups.first?.lowercased()
            found.append((match.full, .date(word == "tomorrow" ? .tomorrow : .today)))
        }
        for match in search(#"\b("# + names + #")\b"#, in: text) {
            let word = (match.groups.first ?? "").lowercased()
            guard let weekday = weekday(in: word) else { continue }
            if abbreviations.contains(word) && !abbreviationIsADay(in: text, match: match.full) { continue }
            found.append((includingOn(text, match.full), .date(.weekday(weekday, next: false))))
        }
        return found
    }

    /// "Lunch on friday" → the "on" belongs to the date, not the title.
    private static func includingOn(_ text: String, _ range: Range<String.Index>) -> Range<String.Index> {
        let before = text[text.startIndex..<range.lowerBound]
        let trimmed = before.reversed().drop { $0.isWhitespace }
        guard trimmed.count >= 2 else { return range }
        let word = String(trimmed.prefix(2).reversed()).lowercased()
        guard word == "on" else { return range }
        let wordStart = text.index(range.lowerBound, offsetBy: -(before.count - trimmed.count) - 2)
        if wordStart > text.startIndex, !text[text.index(before: wordStart)].isWhitespace { return range }
        return wordStart..<range.upperBound
    }

    private static let abbreviations: Set<String> = ["sun", "mon", "tue", "tues", "wed", "thu", "thur", "thurs", "fri", "sat"]

    /// "Call mom fri" and "on sat at 10" mean a day; "Buy sun cream" and "sat down with Ana" don't.
    /// A short day name counts when "on" comes before it, or when the text ends, a number,
    /// a comma, or a time word comes after it.
    private static func abbreviationIsADay(in text: String, match: Range<String.Index>) -> Bool {
        let before = text[text.startIndex..<match.lowerBound]
            .split(whereSeparator: \.isWhitespace).last?.lowercased()
        if before == "on" { return true }
        let after = text[match.upperBound...].drop { $0 == " " || $0 == "." }
        guard let first = after.first else { return true }
        if first.isNumber || first == "," { return true }
        let nextWord = after.prefix { $0.isLetter }.lowercased()
        return ["at", "noon", "midnight", "for", "morning", "afternoon", "evening", "night"].contains(nextWord)
    }

    private static func times(in text: String) -> [(Range<String.Index>, Payload)] {
        var found: [(Range<String.Index>, Payload)] = []
        let clock = #"\b(\d{1,2}):(\d{2})\s*(am|pm)?\b"#
        for match in search(clock, in: text) {
            guard let hour = Int(match.groups.first ?? ""), let minute = Int(match.groups.dropFirst().first ?? "") else { continue }
            let mark = Self.clock(hour: hour, minute: minute, ampm: match.groups.count > 2 ? match.groups[2] : "", hadColon: true)
            found.append((match.full, .time(mark)))
        }
        for match in search(#"\b(?:at\s+)?(\d{1,2})\s*(am|pm)\b"#, in: text) {
            guard let hour = Int(match.groups.first ?? "") else { continue }
            let mark = Self.clock(hour: hour, minute: 0, ampm: match.groups.dropFirst().first ?? "", hadColon: false)
            found.append((match.full, .time(mark)))
        }
        for match in search(#"\b(?:at\s+)?(noon|midnight)\b"#, in: text) {
            let word = match.groups.first?.lowercased()
            let mark = ClockMark(style: word == "noon" ? .noon : .midnight)
            found.append((match.full, .time(mark)))
        }
        let atPattern = #"\bat\s+(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\b"#
        for match in search(atPattern, in: text) {
            guard let hour = Int(match.groups.first ?? "") else { continue }
            let minuteText = match.groups.count > 1 ? match.groups[1] : ""
            let ampm = match.groups.count > 2 ? match.groups[2] : ""
            let hadColon = !minuteText.isEmpty
            if ampm.isEmpty && !hadColon && followedByProse(text, after: match.full.upperBound) {
                continue
            }
            let minute = Int(minuteText) ?? 0
            let mark = Self.clock(hour: hour, minute: minute, ampm: ampm, hadColon: hadColon)
            found.append((match.full, .time(mark)))
        }
        return found
    }

    private static func calendars(in text: String) -> [(Range<String.Index>, Payload)] {
        var found: [(Range<String.Index>, Payload)] = []
        var index = text.startIndex
        while index < text.endIndex {
            if text[index] == "/" {
                let previousOK = index == text.startIndex || text[text.index(before: index)].isWhitespace
                if previousOK {
                    var end = text.index(after: index)
                    while end < text.endIndex {
                        let character = text[end]
                        if character.isLetter || character.isNumber || character == "_" || character == "-" {
                            end = text.index(after: end)
                        } else {
                            break
                        }
                    }
                    if end > text.index(after: index) {
                        let word = String(text[text.index(after: index)..<end])
                        found.append((index..<end, .calendar(word)))
                    }
                    index = end
                    continue
                }
            }
            index = text.index(after: index)
        }
        return found
    }

    private static func locations(in text: String, claims: [Claim]) -> [(Range<String.Index>, Payload)] {
        // "@Blue Bottle" is a place; "bob@example.com" is not.
        let candidates = text.indices.filter { index in
            text[index] == "@" && (index == text.startIndex || text[text.index(before: index)].isWhitespace)
        }
        guard let at = candidates.first(where: { index in !claims.contains { $0.range.contains(index) } }) else { return [] }
        var end = text.endIndex
        for claim in claims where claim.range.lowerBound > at && claim.range.lowerBound < end {
            end = claim.range.lowerBound
        }
        let raw = text[text.index(after: at)..<end]
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let contentEnd = text.index(text.index(after: at), offsetBy: trimmed.count, limitedBy: end) ?? end
        // trimmed may drop interior edges; use the untrimmed span up to the last non-space.
        var valueEnd = end
        while valueEnd > text.index(after: at) {
            let previous = text.index(before: valueEnd)
            if text[previous].isWhitespace {
                valueEnd = previous
            } else {
                break
            }
        }
        let value = String(text[text.index(after: at)..<valueEnd]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return [] }
        _ = contentEnd
        return [(at..<valueEnd, .location(value))]
    }

    private static func followedByProse(_ text: String, after index: String.Index) -> Bool {
        var cursor = index
        while cursor < text.endIndex, text[cursor].isWhitespace {
            cursor = text.index(after: cursor)
        }
        guard cursor < text.endIndex, text[cursor].isLetter else { return false }
        var end = cursor
        while end < text.endIndex, text[end].isLetter {
            end = text.index(after: end)
        }
        let word = text[cursor..<end].lowercased()
        return !keywords.contains(word)
    }

    private static let keywords: Set<String> = [
        "today", "tomorrow", "every", "next", "for", "noon", "midnight", "all", "weekly", "monthly",
        "sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday",
        "sun", "mon", "tue", "tues", "wed", "thu", "thur", "thurs", "fri", "sat"
    ]

    private static func clock(hour: Int, minute: Int, ampm: String, hadColon: Bool) -> ClockMark {
        let marker = ampm.lowercased()
        if marker == "am" || marker == "pm" {
            return ClockMark(style: .fixed(hour: hour24(hour, pm: marker == "pm"), minute: minute))
        }
        if hour > 12 || hour == 0 {
            return ClockMark(style: .fixed(hour: hour, minute: minute))
        }
        if hadColon {
            return ClockMark(style: .fixed(hour: hour, minute: minute))
        }
        return ClockMark(style: .ambiguous(hour: hour, minute: minute))
    }

    private static func hour24(_ hour: Int, pm: Bool) -> Int {
        if hour == 12 { return pm ? 12 : 0 }
        return pm ? hour + 12 : hour
    }

    private static func weekday(in phrase: String) -> Int? {
        let lower = phrase.lowercased()
        return weekdayWords.first { lower.contains($0.0) }?.1
    }

    private static let monthNames = [
        "january", "february", "march", "april", "june", "july", "august",
        "september", "october", "november", "december",
        "jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "sept", "oct", "nov", "dec"
    ]

    private static func monthNumber(_ word: String) -> Int? {
        let map = [
            "january": 1, "jan": 1, "february": 2, "feb": 2, "march": 3, "mar": 3,
            "april": 4, "apr": 4, "may": 5, "june": 6, "jun": 6, "july": 7, "jul": 7,
            "august": 8, "aug": 8, "september": 9, "sep": 9, "sept": 9, "october": 10, "oct": 10,
            "november": 11, "nov": 11, "december": 12, "dec": 12
        ]
        return map[word.lowercased()]
    }

    private static func valid(month: Int, day: Int, year: Int?, calendar: Calendar) -> Bool {
        guard (1...12).contains(month), (1...31).contains(day) else { return false }
        var parts = DateComponents()
        parts.year = year.map { $0 < 100 ? 2000 + $0 : $0 } ?? 2026
        parts.month = month
        parts.day = day
        return calendar.date(from: parts) != nil
    }

    private static func monthFirst(_ locale: Locale) -> Bool {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate("Md")
        let pattern = formatter.dateFormat ?? "M/d"
        guard let month = pattern.firstIndex(of: "M"), let day = pattern.firstIndex(of: "d") else { return true }
        return month < day
    }
}

private struct TextMatch {
    var full: Range<String.Index>
    var groups: [String]
}

private func search(_ pattern: String, in text: String) -> [TextMatch] {
    guard let expression = RegexCache.shared.expression(pattern) else { return [] }
    let range = NSRange(text.startIndex..<text.endIndex, in: text)
    return expression.matches(in: text, range: range).compactMap { match in
        guard let full = Range(match.range, in: text) else { return nil }
        var groups: [String] = []
        if match.numberOfRanges > 1 {
            for index in 1..<match.numberOfRanges {
                let group = match.range(at: index)
                if group.location != NSNotFound, let swiftRange = Range(group, in: text) {
                    groups.append(String(text[swiftRange]))
                } else {
                    groups.append("")
                }
            }
        }
        return TextMatch(full: full, groups: groups)
    }
}

private struct ResolvedSchedule {
    var start: Date?
    var end: Date?
    var isAllDay: Bool
    var recurrence: QuickAddRecurrence?
    var location: String?
    var calendarHint: String?
    var specifiesDate: Bool
    var specifiesTime: Bool
}

private enum Resolver {
    static func resolve(claims: [Claim], now: Date, calendar: Calendar, mode: QuickAddMode) -> ResolvedSchedule {
        let recurrence = claims.compactMap { claim -> QuickAddRecurrence? in
            if case .recurrence(let value) = claim.payload { return value }
            return nil
        }.first
        let duration = claims.compactMap { claim -> TimeInterval? in
            if case .duration(let value) = claim.payload { return value }
            return nil
        }.first
        let date = claims.compactMap { claim -> DateIntent? in
            if case .date(let value) = claim.payload { return value }
            return nil
        }.first
        let looseTime = claims.compactMap { claim -> ClockMark? in
            if case .time(let value) = claim.payload { return value }
            return nil
        }.first
        let range = claims.compactMap { claim -> (ClockMark, ClockMark)? in
            if case .range(let start, let end) = claim.payload { return (start, end) }
            return nil
        }.first
        let location = claims.compactMap { claim -> String? in
            if case .location(let value) = claim.payload { return value }
            return nil
        }.first
        let hint = claims.compactMap { claim -> String? in
            if case .calendar(let value) = claim.payload { return value }
            return nil
        }.first
        let allDay = claims.contains { if case .allDay = $0.payload { return true } else { return false } }
        let specifiesDate = date != nil || (recurrence != nil && date == nil && isDateBearing(recurrence))
        let specifiesTime = looseTime != nil || range != nil

        let placed = place(
            date: date,
            recurrence: recurrence,
            time: looseTime,
            range: range,
            duration: duration,
            allDay: allDay,
            now: now,
            calendar: calendar
        )
        let shouldFill = mode == .event || specifiesDate || specifiesTime || allDay
        return ResolvedSchedule(
            start: shouldFill ? placed.start : nil,
            end: shouldFill ? placed.end : nil,
            isAllDay: allDay,
            recurrence: recurrence,
            location: location,
            calendarHint: hint,
            specifiesDate: date != nil || (recurrence?.isDateBearing ?? false),
            specifiesTime: specifiesTime
        )
    }

    private static func isDateBearing(_ recurrence: QuickAddRecurrence?) -> Bool {
        recurrence?.isDateBearing ?? false
    }

    private static func place(
        date: DateIntent?,
        recurrence: QuickAddRecurrence?,
        time: ClockMark?,
        range: (ClockMark, ClockMark)?,
        duration: TimeInterval?,
        allDay: Bool,
        now: Date,
        calendar: Calendar
    ) -> (start: Date, end: Date) {
        let today = calendar.startOfDay(for: now)
        let anchor = anchorDay(date: date, recurrence: recurrence, today: today, now: now, calendar: calendar)
        if allDay {
            let end = calendar.date(byAdding: .day, value: 1, to: anchor.day) ?? anchor.day
            return (anchor.day, end)
        }

        var start: Date
        var end: Date
        if let range {
            let pair = apply(range: range, on: anchor.day, now: now, futureDay: anchor.future, calendar: calendar)
            start = pair.start
            end = pair.end
        } else if let time {
            start = apply(time, on: anchor.day, now: now, futureDay: anchor.future, calendar: calendar) ?? anchor.day
            end = start.addingTimeInterval(duration ?? 30 * 60)
        } else {
            let clock = halfHour(after: now, calendar: calendar)
            start = set(anchor.day, hour: clock.hour, minute: clock.minute, calendar: calendar) ?? anchor.day
            end = start.addingTimeInterval(duration ?? 30 * 60)
        }
        if end <= start {
            end = calendar.date(byAdding: .day, value: 1, to: end) ?? end
        }

        if end <= now {
            let rolled = roll(start: start, end: end, date: date, recurrence: recurrence, calendar: calendar)
            start = rolled.start
            end = rolled.end
        }
        return (start, end)
    }

    private static func anchorDay(
        date: DateIntent?,
        recurrence: QuickAddRecurrence?,
        today: Date,
        now: Date,
        calendar: Calendar
    ) -> (day: Date, future: Bool) {
        if let date {
            switch date {
            case .today:
                return (today, false)
            case .tomorrow:
                let day = calendar.date(byAdding: .day, value: 1, to: today) ?? today
                return (day, true)
            case .inDays(let count):
                let day = calendar.date(byAdding: .day, value: count, to: today) ?? today
                return (day, count > 0)
            case .weekday(let weekday, let next):
                let day = weekdayDate(weekday, next: next, today: today, calendar: calendar)
                return (day, !calendar.isDate(day, inSameDayAs: today))
            case .monthDay(let month, let day, let year):
                let resolved = monthDate(month: month, day: day, year: year, now: now, calendar: calendar)
                return (resolved, !calendar.isDate(resolved, inSameDayAs: today))
            }
        }
        if case .weekdays = recurrence {
            let weekday = calendar.component(.weekday, from: today)
            if weekday == 1 || weekday == 7 {
                let monday = nextWeekday(after: today, calendar: calendar) ?? today
                return (monday, true)
            }
        }
        if case .weeklyOn(let weekday) = recurrence {
            let day = weekdayDate(weekday, next: false, today: today, calendar: calendar)
            return (day, !calendar.isDate(day, inSameDayAs: today))
        }
        return (today, false)
    }

    private static func roll(
        start: Date,
        end: Date,
        date: DateIntent?,
        recurrence: QuickAddRecurrence?,
        calendar: Calendar
    ) -> (start: Date, end: Date) {
        let length = end.timeIntervalSince(start)
        let moved: Date?
        switch date {
        case .today, .tomorrow, .inDays, .monthDay:
            return (start, end)
        case .weekday:
            moved = calendar.date(byAdding: .day, value: 7, to: start)
        case nil:
            switch recurrence {
            case .weekdays:
                moved = nextWeekday(after: start, calendar: calendar)
            case .weekly, .weeklyOn:
                moved = calendar.date(byAdding: .day, value: 7, to: start)
            case .monthly:
                moved = calendar.date(byAdding: .month, value: 1, to: start)
            case .daily, nil:
                moved = calendar.date(byAdding: .day, value: 1, to: start)
            }
        }
        guard let moved else { return (start, end) }
        return (moved, moved.addingTimeInterval(length))
    }

    private static func nextWeekday(after date: Date, calendar: Calendar) -> Date? {
        var cursor = date
        for _ in 0..<7 {
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { return nil }
            cursor = next
            let weekday = calendar.component(.weekday, from: cursor)
            if (2...6).contains(weekday) { return cursor }
        }
        return nil
    }

    private static func weekdayDate(_ weekday: Int, next: Bool, today: Date, calendar: Calendar) -> Date {
        let current = calendar.component(.weekday, from: today)
        var delta = (weekday - current + 7) % 7
        if next && delta == 0 { delta = 7 }
        return calendar.date(byAdding: .day, value: delta, to: today) ?? today
    }

    private static func monthDate(month: Int, day: Int, year: Int?, now: Date, calendar: Calendar) -> Date {
        if let year {
            let full = year < 100 ? 2000 + year : year
            return set(year: full, month: month, day: day, calendar: calendar) ?? calendar.startOfDay(for: now)
        }
        let thisYear = calendar.component(.year, from: now)
        let candidate = set(year: thisYear, month: month, day: day, calendar: calendar) ?? now
        if calendar.startOfDay(for: candidate) < calendar.startOfDay(for: now) {
            return set(year: thisYear + 1, month: month, day: day, calendar: calendar) ?? candidate
        }
        return candidate
    }

    private static func apply(
        range: (ClockMark, ClockMark),
        on day: Date,
        now: Date,
        futureDay: Bool,
        calendar: Calendar
    ) -> (start: Date, end: Date) {
        // "2-4pm": the fixed end decides whether an ambiguous start is AM or PM.
        if case .ambiguous(let hour, let minute) = range.0.style, case .fixed(let endHour, let endMinute) = range.1.style {
            let end = set(day, hour: endHour, minute: endMinute, calendar: calendar) ?? day
            let asPM = set(day, hour: hour == 12 ? 12 : hour + 12, minute: minute, calendar: calendar) ?? end
            let asAM = set(day, hour: hour == 12 ? 0 : hour, minute: minute, calendar: calendar) ?? end
            if asPM < end { return (asPM, end) }
            if asAM < end { return (asAM, end) }
            return (asPM, end)
        }

        let start = apply(range.0, on: day, now: now, futureDay: futureDay, calendar: calendar) ?? day
        return (start, rangeEnd(range.1, after: start, on: day, calendar: calendar))
    }

    /// The end of a range is the first reading of its clock that falls after the start,
    /// so "10-12" ends at noon, "11-1" at 13:00 and "9:30-11" at 11:00.
    private static func rangeEnd(_ mark: ClockMark, after start: Date, on day: Date, calendar: Calendar) -> Date {
        let candidates: [Date]
        switch mark.style {
        case .ambiguous(let hour, let minute):
            candidates = [
                set(day, hour: hour == 12 ? 0 : hour, minute: minute, calendar: calendar),
                set(day, hour: hour == 12 ? 12 : hour + 12, minute: minute, calendar: calendar),
            ].compactMap { $0 }
        case .fixed(let hour, let minute):
            candidates = [set(day, hour: hour, minute: minute, calendar: calendar)].compactMap { $0 }
        case .noon:
            candidates = [set(day, hour: 12, minute: 0, calendar: calendar)].compactMap { $0 }
        case .midnight:
            candidates = [set(day, hour: 0, minute: 0, calendar: calendar)].compactMap { $0 }
        }
        let withNextDay = candidates + candidates.compactMap { calendar.date(byAdding: .day, value: 1, to: $0) }
        return withNextDay.filter { $0 > start }.min() ?? start
    }

    private static func apply(
        _ mark: ClockMark,
        on day: Date,
        now: Date,
        futureDay: Bool,
        calendar: Calendar
    ) -> Date? {
        switch mark.style {
        case .fixed(let hour, let minute):
            return set(day, hour: hour, minute: minute, calendar: calendar)
        case .noon:
            return set(day, hour: 12, minute: 0, calendar: calendar)
        case .midnight:
            return set(day, hour: 0, minute: 0, calendar: calendar)
        case .ambiguous(let hour, let minute):
            let am = set(day, hour: hour == 12 ? 0 : hour, minute: minute, calendar: calendar) ?? day
            let pm = set(day, hour: hour == 12 ? 12 : hour + 12, minute: minute, calendar: calendar) ?? day
            // On another day there is no "now" to compare with: 8–11 reads as morning,
            // 12 as noon and 1–7 as afternoon or evening.
            if futureDay { return (8...11).contains(hour) ? am : pm }
            let upcoming = [am, pm].filter { $0 > now }.sorted()
            return upcoming.first ?? pm
        }
    }

    private static func halfHour(after now: Date, calendar: Calendar) -> (hour: Int, minute: Int) {
        let parts = calendar.dateComponents([.hour, .minute, .second, .nanosecond], from: now)
        var hour = parts.hour ?? 0
        var minute = parts.minute ?? 0
        let second = parts.second ?? 0
        let nano = parts.nanosecond ?? 0
        let onBoundary = (minute == 0 || minute == 30) && second == 0 && nano == 0
        if onBoundary {
            if minute == 0 {
                minute = 30
            } else {
                hour += 1
                minute = 0
            }
        } else if minute < 30 {
            minute = 30
        } else {
            hour += 1
            minute = 0
        }
        if hour >= 24 {
            hour -= 24
        }
        return (hour, minute)
    }

    private static func set(_ day: Date, hour: Int, minute: Int, calendar: Calendar) -> Date? {
        var parts = calendar.dateComponents([.year, .month, .day], from: day)
        parts.hour = hour
        parts.minute = minute
        parts.second = 0
        return calendar.date(from: parts)
    }

    private static func set(year: Int, month: Int, day: Int, calendar: Calendar) -> Date? {
        var parts = DateComponents()
        parts.year = year
        parts.month = month
        parts.day = day
        parts.hour = 0
        parts.minute = 0
        parts.second = 0
        parts.timeZone = calendar.timeZone
        parts.calendar = calendar
        return calendar.date(from: parts)
    }
}

private extension QuickAddRecurrence {
    var isDateBearing: Bool {
        switch self {
        case .weeklyOn, .weekdays:
            return true
        case .daily, .weekly, .monthly:
            return false
        }
    }
}
