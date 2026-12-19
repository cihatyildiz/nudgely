import Foundation

extension Date.FormatStyle {
    func inTimeZone(_ timeZone: TimeZone) -> Date.FormatStyle {
        var copy = self
        copy.timeZone = timeZone
        return copy
    }
}
