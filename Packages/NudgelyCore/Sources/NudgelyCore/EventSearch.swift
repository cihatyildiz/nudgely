import Foundation

/// Finds events by words in their title, location or notes.
///
/// Every word typed must appear somewhere (in any order, ignoring case and accents).
/// Title matches come first; then upcoming events soonest first, then past events most recent first.
public enum EventSearch {
    public static func results(for query: String, in events: [CalendarEvent], now: Date, limit: Int = 8) -> [CalendarEvent] {
        let words = TextFolding.words(query)
        guard !words.isEmpty else { return [] }
        var seen: Set<String> = []
        let scored = events.compactMap { event -> (event: CalendarEvent, titleHit: Bool)? in
            guard seen.insert(event.id).inserted else { return nil }
            let title = TextFolding.fold(event.title)
            let rest = TextFolding.fold([event.location, event.notes].compactMap { $0 }.joined(separator: " "))
            let all = title + " " + rest
            guard words.allSatisfy({ all.contains($0) }) else { return nil }
            return (event, words.allSatisfy { title.contains($0) })
        }
        let sorted = scored.sorted { lhs, rhs in
            if lhs.titleHit != rhs.titleHit { return lhs.titleHit }
            let lhsUpcoming = lhs.event.end >= now
            let rhsUpcoming = rhs.event.end >= now
            if lhsUpcoming != rhsUpcoming { return lhsUpcoming }
            return lhsUpcoming ? lhs.event.start < rhs.event.start : lhs.event.start > rhs.event.start
        }
        return Array(sorted.prefix(limit).map(\.event))
    }
}

/// Case- and accent-insensitive text helpers shared by search and command matching.
public enum TextFolding {
    public static func fold(_ text: String) -> String {
        // Turkish dotless "ı" isn't an accented "i", so folding alone keeps it apart.
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .replacingOccurrences(of: "ı", with: "i")
    }

    public static func words(_ text: String) -> [String] {
        fold(text).split(whereSeparator: { $0.isWhitespace || $0 == "," }).map(String.init)
    }
}

/// Matches what's typed in the command bar against an action's name and keywords:
/// every typed word must start one of the action's words ("cop ag" → "Copy today's agenda").
public enum CommandMatcher {
    public static func matches(_ query: String, title: String, keywords: [String] = []) -> Bool {
        let typed = TextFolding.words(query)
        guard !typed.isEmpty, typed.joined().count >= 2 else { return false }
        let candidates = TextFolding.words(([title] + keywords).joined(separator: " "))
            .map { $0.trimmingCharacters(in: .punctuationCharacters) }
        return typed.allSatisfy { word in candidates.contains { $0.hasPrefix(word) } }
    }
}
