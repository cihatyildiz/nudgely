import Foundation

public struct WorkingHours: Equatable, Sendable {
    public var startHour: Int
    public var startMinute: Int
    public var endHour: Int
    public var endMinute: Int
    public var weekdays: Set<Int>
    public var minimumSlot: TimeInterval
    public var buffer: TimeInterval
    public var tentativeAsBusy: Bool
    public var allDayBlocks: Bool

    public init(
        startHour: Int = 9,
        startMinute: Int = 0,
        endHour: Int = 17,
        endMinute: Int = 0,
        weekdays: Set<Int> = [2, 3, 4, 5, 6],
        minimumSlot: TimeInterval = 30 * 60,
        buffer: TimeInterval = 0,
        tentativeAsBusy: Bool = true,
        allDayBlocks: Bool = false
    ) {
        self.startHour = startHour
        self.startMinute = startMinute
        self.endHour = endHour
        self.endMinute = endMinute
        self.weekdays = weekdays
        self.minimumSlot = minimumSlot
        self.buffer = buffer
        self.tentativeAsBusy = tentativeAsBusy
        self.allDayBlocks = allDayBlocks
    }
}

enum WorkingWindow {
    static func interval(
        on day: Date,
        hours: WorkingHours,
        now: Date?,
        calendar: Calendar
    ) -> DateInterval? {
        let startOfDay = calendar.startOfDay(for: day)
        let weekday = calendar.component(.weekday, from: startOfDay)
        guard hours.weekdays.contains(weekday) else { return nil }
        // An end of 24:00 means the end of the day; `bySettingHour: 24` would return nil.
        let endOfWorkday = hours.endHour >= 24
            ? calendar.date(byAdding: .day, value: 1, to: startOfDay)
            : calendar.date(bySettingHour: hours.endHour, minute: hours.endMinute, second: 0, of: startOfDay)
        guard let workStart = calendar.date(bySettingHour: hours.startHour, minute: hours.startMinute, second: 0, of: startOfDay),
              let workEnd = endOfWorkday,
              workEnd > workStart else { return nil }

        var start = workStart
        if let now, calendar.isDate(startOfDay, inSameDayAs: now) {
            let quarter = AvailabilityMath.nextQuarter(after: now, calendar: calendar)
            if quarter > start { start = quarter }
        }
        guard start < workEnd else { return nil }
        return DateInterval(start: start, end: workEnd)
    }
}

enum AvailabilityMath {
    static func nextQuarter(after now: Date, calendar: Calendar) -> Date {
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second, .nanosecond], from: now)
        let minute = parts.minute ?? 0
        let second = parts.second ?? 0
        let nano = parts.nanosecond ?? 0
        let onBoundary = minute % 15 == 0 && second == 0 && nano == 0
        let add = onBoundary ? 15 : (15 - (minute % 15))
        var snapped = parts
        snapped.minute = minute
        snapped.second = 0
        snapped.nanosecond = 0
        let base = calendar.date(from: snapped) ?? now
        return base.addingTimeInterval(TimeInterval(add * 60))
    }

    static func merge(_ intervals: [DateInterval]) -> [DateInterval] {
        let sorted = intervals.sorted { $0.start < $1.start }
        var merged: [DateInterval] = []
        for interval in sorted {
            guard var last = merged.last else {
                merged.append(interval)
                continue
            }
            if interval.start <= last.end {
                last.end = max(last.end, interval.end)
                merged[merged.count - 1] = last
            } else {
                merged.append(interval)
            }
        }
        return merged
    }

    static func freeSlices(window: DateInterval, busy: [DateInterval], minimum: TimeInterval) -> [DateInterval] {
        var cursor = window.start
        var slices: [DateInterval] = []
        for block in merge(busy) {
            let blockStart = max(block.start, window.start)
            let blockEnd = min(block.end, window.end)
            guard blockEnd > window.start && blockStart < window.end else { continue }
            if blockStart > cursor {
                slices.append(DateInterval(start: cursor, end: blockStart))
            }
            cursor = max(cursor, blockEnd)
        }
        if cursor < window.end {
            slices.append(DateInterval(start: cursor, end: window.end))
        }
        return slices.filter { $0.duration + 0.5 >= minimum }
    }

    static func freeDuration(window: DateInterval, busy: [DateInterval]) -> TimeInterval {
        freeSlices(window: window, busy: busy, minimum: 0).reduce(0) { $0 + $1.duration }
    }
}

public enum AvailabilityFinder {
    public static func freeSlots(
        events: [CalendarEvent],
        from: Date,
        through: Date,
        now: Date,
        hours: WorkingHours,
        calendar: Calendar
    ) -> [TimeSlot] {
        guard through > from else { return [] }
        var slots: [TimeSlot] = []
        var day = calendar.startOfDay(for: from)
        while day < through {
            defer { day = calendar.date(byAdding: .day, value: 1, to: day) ?? through }
            guard var window = WorkingWindow.interval(on: day, hours: hours, now: now, calendar: calendar) else { continue }
            if window.end <= from || window.start >= through { continue }
            if window.start < from { window.start = from }
            if window.end > through { window.end = through }
            guard window.end > window.start else { continue }

            let busy = busyIntervals(events: events, window: window, hours: hours)
            let slices = AvailabilityMath.freeSlices(window: window, busy: busy, minimum: hours.minimumSlot)
            slots.append(contentsOf: slices.map { TimeSlot(start: $0.start, end: $0.end) })
        }
        return slots
    }

    /// Next free slot of at least `minimum` starting today, otherwise tomorrow. Ignores the caller's minimum and uses `minimum`.
    public static func nextBlock(
        events: [CalendarEvent],
        duration: TimeInterval,
        now: Date,
        hours: WorkingHours,
        calendar: Calendar
    ) -> TimeSlot? {
        let today = calendar.startOfDay(for: now)
        guard let end = calendar.date(byAdding: .day, value: 2, to: today) else { return nil }
        var relaxed = hours
        relaxed.minimumSlot = duration
        return freeSlots(events: events, from: now, through: end, now: now, hours: relaxed, calendar: calendar)
            .first { $0.end.timeIntervalSince($0.start) + 0.5 >= duration }
    }

    private static func busyIntervals(
        events: [CalendarEvent],
        window: DateInterval,
        hours: WorkingHours
    ) -> [DateInterval] {
        events.compactMap { event in
            guard event.myStatus != .declined else { return nil }
            if event.myStatus == .tentative && !hours.tentativeAsBusy { return nil }
            if event.isAllDay && !hours.allDayBlocks { return nil }
            let start = event.start.addingTimeInterval(-hours.buffer)
            let end = event.end.addingTimeInterval(hours.buffer)
            guard end > window.start && start < window.end else { return nil }
            return DateInterval(start: start, end: end)
        }
    }
}
