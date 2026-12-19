import Foundation

public struct WorldTimeMatch: Equatable, Sendable {
    /// The place as it should be shown ("Tokyo", "San Francisco", "UTC").
    public var place: String
    public var timeZone: TimeZone

    public init(place: String, timeZone: TimeZone) {
        self.place = place
        self.timeZone = timeZone
    }
}

/// "time in Tokyo", "what time is it in NYC", "london time": the clock somewhere else.
public enum WorldTime {
    /// Reads a world-time question. Plain words like "tokyo" alone are left for search.
    public static func match(_ query: String) -> WorldTimeMatch? {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let patterns = [
            #"^(?:what(?:'s|s| is)?\s+(?:the\s+)?)?time\s+(?:is\s+it\s+)?(?:in|at)\s+(.+?)\??$"#,
            #"^(.+?)\s+time\??$"#,
        ]
        for pattern in patterns {
            guard let expression = RegexCache.shared.expression(pattern) else { continue }
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            guard let found = expression.firstMatch(in: text, range: range),
                  let placeRange = Range(found.range(at: 1), in: text) else { continue }
            if let match = zone(forPlace: String(text[placeRange])) { return match }
        }
        return nil
    }

    /// A city, country shorthand or zone abbreviation → its time zone.
    public static func zone(forPlace raw: String) -> WorldTimeMatch? {
        let place = raw.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        let key = TextFolding.fold(place)
        guard !key.isEmpty else { return nil }
        if let alias = aliases[key], let zone = TimeZone(identifier: alias.identifier) {
            return WorldTimeMatch(place: alias.name, timeZone: zone)
        }
        for identifier in TimeZone.knownTimeZoneIdentifiers {
            let city = identifier.split(separator: "/").last.map(String.init) ?? identifier
            let name = city.replacingOccurrences(of: "_", with: " ")
            if TextFolding.fold(name) == key, let zone = TimeZone(identifier: identifier) {
                return WorldTimeMatch(place: name, timeZone: zone)
            }
        }
        if (2...5).contains(key.count), key.allSatisfy(\.isLetter),
           let zone = TimeZone(abbreviation: place.uppercased()) {
            return WorldTimeMatch(place: place.uppercased(), timeZone: zone)
        }
        return nil
    }

    /// The clock there ("02:38"), and how it relates to here ("tomorrow · 6h ahead").
    public static func describe(
        _ match: WorldTimeMatch,
        now: Date,
        calendar: Calendar,
        use24Hour: Bool?
    ) -> (time: String, detail: String) {
        var there = calendar
        there.timeZone = match.timeZone
        let time = ClockFormat.string(now, calendar: there, use24Hour: use24Hour)
        let difference = match.timeZone.secondsFromGMT(for: now) - calendar.timeZone.secondsFromGMT(for: now)
        var parts: [String] = []
        let hereDay = calendar.dateComponents([.year, .month, .day], from: now)
        let thereDay = there.dateComponents([.year, .month, .day], from: now)
        if hereDay != thereDay {
            parts.append(difference > 0 ? "tomorrow" : "yesterday")
        }
        parts.append(offsetText(difference))
        return (time, parts.joined(separator: " · "))
    }

    private static func offsetText(_ seconds: Int) -> String {
        if seconds == 0 { return "same time as here" }
        let minutes = abs(seconds) / 60
        let amount = minutes % 60 == 0 ? "\(minutes / 60)h" : "\(minutes / 60)h \(minutes % 60)m"
        return seconds > 0 ? "\(amount) ahead" : "\(amount) behind"
    }

    private static let aliases: [String: (name: String, identifier: String)] = [
        "sf": ("San Francisco", "America/Los_Angeles"),
        "san francisco": ("San Francisco", "America/Los_Angeles"),
        "la": ("Los Angeles", "America/Los_Angeles"),
        "seattle": ("Seattle", "America/Los_Angeles"),
        "portland": ("Portland", "America/Los_Angeles"),
        "nyc": ("New York", "America/New_York"),
        "boston": ("Boston", "America/New_York"),
        "washington": ("Washington", "America/New_York"),
        "miami": ("Miami", "America/New_York"),
        "austin": ("Austin", "America/Chicago"),
        "dallas": ("Dallas", "America/Chicago"),
        "houston": ("Houston", "America/Chicago"),
        "bangalore": ("Bengaluru", "Asia/Kolkata"),
        "bengaluru": ("Bengaluru", "Asia/Kolkata"),
        "mumbai": ("Mumbai", "Asia/Kolkata"),
        "delhi": ("Delhi", "Asia/Kolkata"),
        "new delhi": ("New Delhi", "Asia/Kolkata"),
        "pune": ("Pune", "Asia/Kolkata"),
        "hyderabad": ("Hyderabad", "Asia/Kolkata"),
        "chennai": ("Chennai", "Asia/Kolkata"),
        "india": ("India", "Asia/Kolkata"),
        "beijing": ("Beijing", "Asia/Shanghai"),
        "china": ("China", "Asia/Shanghai"),
        "japan": ("Japan", "Asia/Tokyo"),
        "uk": ("UK", "Europe/London"),
        "turkey": ("Türkiye", "Europe/Istanbul"),
        "turkiye": ("Türkiye", "Europe/Istanbul"),
        "ankara": ("Ankara", "Europe/Istanbul"),
        "munich": ("Munich", "Europe/Berlin"),
        "frankfurt": ("Frankfurt", "Europe/Berlin"),
        "gdansk": ("Gdańsk", "Europe/Warsaw"),
        "manila": ("Manila", "Asia/Manila"),
        "utc": ("UTC", "UTC"),
        "gmt": ("GMT", "GMT"),
    ]
}
