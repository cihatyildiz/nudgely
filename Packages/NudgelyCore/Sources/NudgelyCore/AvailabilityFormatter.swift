import Foundation

public enum AvailabilityFormatter {
    public static func format(
        slots: [TimeSlot],
        timeZone: TimeZone,
        secondaryTimeZone: TimeZone? = nil,
        calendar: Calendar,
        use24Hour: Bool? = nil
    ) -> String {
        var primary = calendar
        primary.timeZone = timeZone
        let locale = calendar.locale ?? .current
        let grouped = Dictionary(grouping: slots) { slot in
            primary.startOfDay(for: slot.start)
        }
        let days = grouped.keys.sorted()
        var lines = ["I'm free:"]
        if days.isEmpty {
            lines.append("(no open slots)")
        }
        for day in days {
            let daySlots = (grouped[day] ?? []).sorted { $0.start < $1.start }
            let ranges = daySlots.map { slot in
                timeRange(slot.start, slot.end, calendar: primary, locale: locale, use24Hour: use24Hour)
            }
            let heading = dayHeading(day, calendar: primary, locale: locale)
            lines.append("• \(heading): \(ranges.joined(separator: ", "))")
            if let secondaryTimeZone {
                var secondary = primary
                secondary.timeZone = secondaryTimeZone
                let converted = daySlots.map { slot in
                    secondaryRange(slot, primaryDay: day, primary: primary, secondary: secondary, locale: locale, use24Hour: use24Hour)
                }
                lines.append("  → \(converted.joined(separator: ", "))")
            }
        }
        let sample = slots.first?.start ?? Date(timeIntervalSince1970: 0)
        lines.append("(times in \(zoneLabel(timeZone, at: sample, locale: locale)))")
        return lines.joined(separator: "\n")
    }

    private static func dayHeading(_ day: Date, calendar: Calendar, locale: Locale) -> String {
        day.formatted(
            Date.FormatStyle()
                .weekday(.abbreviated)
                .month(.abbreviated)
                .day()
                .locale(locale)
                .inTimeZone(calendar.timeZone)
        )
    }

    private static func timeRange(
        _ start: Date,
        _ end: Date,
        calendar: Calendar,
        locale: Locale,
        use24Hour: Bool?
    ) -> String {
        "\(clock(start, calendar: calendar, locale: locale, use24Hour: use24Hour))–\(clock(end, calendar: calendar, locale: locale, use24Hour: use24Hour))"
    }

    private static func secondaryRange(
        _ slot: TimeSlot,
        primaryDay: Date,
        primary: Calendar,
        secondary: Calendar,
        locale: Locale,
        use24Hour: Bool?
    ) -> String {
        let startDay = secondary.startOfDay(for: slot.start)
        let sameDay = secondary.isDate(startDay, inSameDayAs: slot.end) && primary.isDate(slot.start, inSameDayAs: primaryDay) && secondary.isDate(slot.start, inSameDayAs: primaryDay)
        let clocks = timeRange(slot.start, slot.end, calendar: secondary, locale: locale, use24Hour: use24Hour)
        if sameDay {
            return clocks
        }
        let weekday = slot.start.formatted(
            Date.FormatStyle()
                .weekday(.abbreviated)
                .locale(locale)
                .inTimeZone(secondary.timeZone)
        )
        return "\(weekday) \(clocks)"
    }

    private static func clock(_ date: Date, calendar: Calendar, locale: Locale, use24Hour: Bool?) -> String {
        var withLocale = calendar
        withLocale.locale = locale
        return ClockFormat.string(date, calendar: withLocale, use24Hour: use24Hour)
    }

    private static func zoneLabel(_ timeZone: TimeZone, at date: Date, locale: Locale) -> String {
        let seconds = timeZone.secondsFromGMT(for: date)
        let sign = seconds >= 0 ? "+" : "-"
        let absolute = abs(seconds)
        let hours = absolute / 3600
        let minutes = (absolute % 3600) / 60
        let gmt = minutes == 0 ? "GMT\(sign)\(hours)" : String(format: "GMT%@%d:%02d", sign, hours, minutes)
        let city = timeZone.identifier.split(separator: "/").last.map { $0.replacingOccurrences(of: "_", with: " ") } ?? timeZone.identifier
        let _ = locale
        return "\(gmt), \(city)"
    }
}
