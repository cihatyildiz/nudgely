import Foundation

/// Short clock times ("14:05", "2:05 PM") with an optional 12/24-hour override.
///
/// The override is put on the locale's hour cycle. `Date.FormatStyle.hour(...)` alone
/// follows the locale's own preference, so it can't force 24-hour time in en_US
/// or 12-hour time in tr_TR.
public enum ClockFormat {
    public static func string(_ date: Date, calendar: Calendar, use24Hour: Bool?) -> String {
        if use24Hour == true {
            // Forcing the hour cycle on the locale drops the leading zero ("2:30"); 24-hour
            // time reads "02:30" everywhere, so spell the pattern out.
            var fixed = calendar
            fixed.locale = Locale(identifier: "en_US_POSIX")
            return date.formatted(Date.VerbatimFormatStyle(
                format: "\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits)",
                locale: fixed.locale,
                timeZone: calendar.timeZone,
                calendar: fixed
            ))
        }
        var style = Date.FormatStyle(date: .omitted, time: .shortened)
        style.locale = locale(calendar.locale ?? .current, use24Hour: use24Hour)
        style.timeZone = calendar.timeZone
        return date.formatted(style)
    }

    public static func locale(_ base: Locale, use24Hour: Bool?) -> Locale {
        guard let use24Hour else { return base }
        var components = Locale.Components(locale: base)
        components.hourCycle = use24Hour ? .zeroToTwentyThree : .oneToTwelve
        return Locale(components: components)
    }
}
