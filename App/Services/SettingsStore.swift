import Foundation
import NudgelyCore
import Observation

enum WeekStart: String, Codable, CaseIterable, Identifiable {
    case system, sunday, monday
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: return "System"
        case .sunday: return "Sunday"
        case .monday: return "Monday"
        }
    }
}

enum HourCycleChoice: String, Codable, CaseIterable, Identifiable {
    case system, h12, h24
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: return "System"
        case .h12: return "12-hour"
        case .h24: return "24-hour"
        }
    }
}

/// The menu bar glyph: a calendar page with today's date, or a "time disc" that empties
/// as the next meeting (or the end of a focus session) gets closer.
enum MenuBarIconStyle: String, Codable, CaseIterable, Identifiable {
    case date, timeDisc
    var id: String { rawValue }
    var title: String {
        switch self {
        case .date: return "Today's date"
        case .timeDisc: return "Time disc"
        }
    }
}

enum AvailabilityRange: String, CaseIterable, Identifiable {
    case today, next3, thisWeek, nextWeek
    var id: String { rawValue }
    var title: String {
        switch self {
        case .today: return "Today"
        case .next3: return "Next 3 days"
        case .thisWeek: return "This week"
        case .nextWeek: return "Next week"
        }
    }
}

@MainActor
@Observable
final class SettingsStore {
    var onChange: (@MainActor () -> Void)?
    private var snapshot: StoredSettings {
        didSet {
            guard !isLoading else { return }
            persist()
            onChange?()
        }
    }

    private let defaults: UserDefaults
    private var isLoading = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key),
           let stored = try? JSONDecoder().decode(StoredSettings.self, from: data) {
            snapshot = stored
        } else {
            snapshot = StoredSettings()
        }
    }

    var focusMinutes: Int {
        get { snapshot.focusMinutes }
        set { snapshot.focusMinutes = newValue }
    }
    var focusBufferMinutes: Int {
        get { snapshot.focusBufferMinutes }
        set { snapshot.focusBufferMinutes = newValue }
    }
    var focusWritesToCalendar: Bool {
        get { snapshot.focusWritesToCalendar }
        set { snapshot.focusWritesToCalendar = newValue }
    }
    var headsUpEnabled: Bool {
        get { snapshot.headsUpEnabled }
        set { snapshot.headsUpEnabled = newValue }
    }
    var wrapUpEnabled: Bool {
        get { snapshot.wrapUpEnabled }
        set { snapshot.wrapUpEnabled = newValue }
    }
    var nudgeSound: Bool {
        get { snapshot.nudgeSound }
        set { snapshot.nudgeSound = newValue }
    }
    var fullScreenAlert: Bool {
        get { snapshot.fullScreenAlert }
        set { snapshot.fullScreenAlert = newValue }
    }
    var menuBarIconStyle: MenuBarIconStyle {
        get { snapshot.menuBarIconStyle }
        set { snapshot.menuBarIconStyle = newValue }
    }
    var calmMode: Bool {
        get { snapshot.calmMode }
        set { snapshot.calmMode = newValue }
    }
    var travelMinutes: [String: Int] {
        get { snapshot.travelMinutes }
        set { snapshot.travelMinutes = newValue }
    }
    var focusOnShortcut: String? {
        get { snapshot.focusOnShortcut }
        set { snapshot.focusOnShortcut = newValue }
    }
    var focusOffShortcut: String? {
        get { snapshot.focusOffShortcut }
        set { snapshot.focusOffShortcut = newValue }
    }
    var pinnedReminderID: String? {
        get { snapshot.pinnedReminderID }
        set { snapshot.pinnedReminderID = newValue }
    }
    var menuBarStyle: MenuBarStyle {
        get { snapshot.menuBarStyle }
        set { snapshot.menuBarStyle = newValue }
    }
    var weekStart: WeekStart {
        get { snapshot.weekStart }
        set { snapshot.weekStart = newValue }
    }
    var hourCycle: HourCycleChoice {
        get { snapshot.hourCycle }
        set { snapshot.hourCycle = newValue }
    }
    var hiddenCalendarIDs: Set<String> {
        get { Set(snapshot.hiddenCalendarIDs) }
        set { snapshot.hiddenCalendarIDs = Array(newValue).sorted() }
    }
    var defaultCalendarID: String? {
        get { snapshot.defaultCalendarID }
        set { snapshot.defaultCalendarID = newValue }
    }
    var focusCalendarID: String? {
        get { snapshot.focusCalendarID }
        set { snapshot.focusCalendarID = newValue }
    }
    var alertsEnabled: Bool {
        get { snapshot.alertsEnabled }
        set { snapshot.alertsEnabled = newValue }
    }
    var leadMinutes: Int {
        get { snapshot.leadMinutes }
        set { snapshot.leadMinutes = newValue }
    }
    var linksOnly: Bool {
        get { snapshot.linksOnly }
        set { snapshot.linksOnly = newValue }
    }
    var soundEnabled: Bool {
        get { snapshot.soundEnabled }
        set { snapshot.soundEnabled = newValue }
    }
    var excludedAlertCalendarIDs: Set<String> {
        get { Set(snapshot.excludedAlertCalendarIDs) }
        set { snapshot.excludedAlertCalendarIDs = Array(newValue).sorted() }
    }
    var workStartMinutes: Int {
        get { snapshot.workStartMinutes }
        set { snapshot.workStartMinutes = newValue }
    }
    var workEndMinutes: Int {
        get { snapshot.workEndMinutes }
        set { snapshot.workEndMinutes = newValue }
    }
    var workWeekdays: Set<Int> {
        get { Set(snapshot.workWeekdays) }
        set { snapshot.workWeekdays = Array(newValue).sorted() }
    }
    var minimumSlotMinutes: Int {
        get { snapshot.minimumSlotMinutes }
        set { snapshot.minimumSlotMinutes = newValue }
    }
    var bufferMinutes: Int {
        get { snapshot.bufferMinutes }
        set { snapshot.bufferMinutes = newValue }
    }
    var tentativeAsBusy: Bool {
        get { snapshot.tentativeAsBusy }
        set { snapshot.tentativeAsBusy = newValue }
    }
    var allDayBlocks: Bool {
        get { snapshot.allDayBlocks }
        set { snapshot.allDayBlocks = newValue }
    }
    var secondaryTimeZoneID: String? {
        get { snapshot.secondaryTimeZoneID }
        set { snapshot.secondaryTimeZoneID = newValue }
    }
    var remindersEnabled: Bool {
        get { snapshot.remindersEnabled }
        set { snapshot.remindersEnabled = newValue }
    }
    var visibleReminderListIDs: Set<String>? {
        get { snapshot.visibleReminderListIDs.map(Set.init) }
        set { snapshot.visibleReminderListIDs = newValue.map { Array($0).sorted() } }
    }
    var defaultReminderListID: String? {
        get { snapshot.defaultReminderListID }
        set { snapshot.defaultReminderListID = newValue }
    }
    var titleLimit: Int {
        get { snapshot.titleLimit }
        set { snapshot.titleLimit = newValue }
    }
    var withinHours: Double {
        get { snapshot.withinHours }
        set { snapshot.withinHours = newValue }
    }
    var includeDeclined: Bool {
        get { snapshot.includeDeclined }
        set { snapshot.includeDeclined = newValue }
    }
    var extraMeetingDomains: [String] {
        get { snapshot.extraMeetingDomains }
        set { snapshot.extraMeetingDomains = newValue }
    }

    func makeCalendar() -> Calendar {
        var calendar = Calendar.current
        switch weekStart {
        case .system: break
        case .sunday: calendar.firstWeekday = 1
        case .monday: calendar.firstWeekday = 2
        }
        return calendar
    }

    func workingHours() -> WorkingHours {
        WorkingHours(
            startHour: workStartMinutes / 60,
            startMinute: workStartMinutes % 60,
            endHour: workEndMinutes / 60,
            endMinute: workEndMinutes % 60,
            weekdays: workWeekdays,
            minimumSlot: TimeInterval(minimumSlotMinutes * 60),
            buffer: TimeInterval(bufferMinutes * 60),
            tentativeAsBusy: tentativeAsBusy,
            allDayBlocks: allDayBlocks
        )
    }

    func use24Hour(for calendar: Calendar) -> Bool? {
        switch hourCycle {
        case .system: return nil
        case .h12: return false
        case .h24: return true
        }
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: Self.key)
    }

    private static let key = "nudgely.settings"
}

private struct StoredSettings: Codable {
    var menuBarStyle: MenuBarStyle = .countdown
    var weekStart: WeekStart = .system
    var hourCycle: HourCycleChoice = .system
    var hiddenCalendarIDs: [String] = []
    var defaultCalendarID: String?
    var focusCalendarID: String?
    var alertsEnabled: Bool = true
    var leadMinutes: Int = 1
    var linksOnly: Bool = true
    var soundEnabled: Bool = true
    var excludedAlertCalendarIDs: [String] = []
    var workStartMinutes: Int = 9 * 60
    var workEndMinutes: Int = 17 * 60
    var workWeekdays: [Int] = [2, 3, 4, 5, 6]
    var minimumSlotMinutes: Int = 30
    var bufferMinutes: Int = 0
    var tentativeAsBusy: Bool = true
    var allDayBlocks: Bool = false
    var secondaryTimeZoneID: String?
    var remindersEnabled: Bool = false
    var visibleReminderListIDs: [String]?
    var defaultReminderListID: String?
    var titleLimit: Int = 20
    var withinHours: Double = 12
    var includeDeclined: Bool = false
    var extraMeetingDomains: [String] = []
    var focusMinutes: Int = 25
    var focusBufferMinutes: Int = 5
    var focusWritesToCalendar: Bool = false
    var headsUpEnabled: Bool = true
    var wrapUpEnabled: Bool = true
    var nudgeSound: Bool = false
    var fullScreenAlert: Bool = false
    var menuBarIconStyle: MenuBarIconStyle = .date
    var calmMode: Bool = false
    var travelMinutes: [String: Int] = [:]
    var focusOnShortcut: String?
    var focusOffShortcut: String?
    var pinnedReminderID: String?

    init() {}

    /// Reads each key on its own and keeps the default for any that is missing or unreadable,
    /// so settings saved by an older or newer version are never thrown away wholesale.
    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? box.decodeIfPresent(T.self, forKey: key)) ?? fallback
        }
        func optional<T: Decodable>(_ key: CodingKeys) -> T? {
            try? box.decodeIfPresent(T.self, forKey: key)
        }
        menuBarStyle = read(.menuBarStyle, menuBarStyle)
        weekStart = read(.weekStart, weekStart)
        hourCycle = read(.hourCycle, hourCycle)
        hiddenCalendarIDs = read(.hiddenCalendarIDs, hiddenCalendarIDs)
        defaultCalendarID = optional(.defaultCalendarID)
        focusCalendarID = optional(.focusCalendarID)
        alertsEnabled = read(.alertsEnabled, alertsEnabled)
        leadMinutes = read(.leadMinutes, leadMinutes)
        linksOnly = read(.linksOnly, linksOnly)
        soundEnabled = read(.soundEnabled, soundEnabled)
        excludedAlertCalendarIDs = read(.excludedAlertCalendarIDs, excludedAlertCalendarIDs)
        workStartMinutes = read(.workStartMinutes, workStartMinutes)
        workEndMinutes = read(.workEndMinutes, workEndMinutes)
        workWeekdays = read(.workWeekdays, workWeekdays)
        minimumSlotMinutes = read(.minimumSlotMinutes, minimumSlotMinutes)
        bufferMinutes = read(.bufferMinutes, bufferMinutes)
        tentativeAsBusy = read(.tentativeAsBusy, tentativeAsBusy)
        allDayBlocks = read(.allDayBlocks, allDayBlocks)
        secondaryTimeZoneID = optional(.secondaryTimeZoneID)
        remindersEnabled = read(.remindersEnabled, remindersEnabled)
        visibleReminderListIDs = optional(.visibleReminderListIDs)
        defaultReminderListID = optional(.defaultReminderListID)
        titleLimit = read(.titleLimit, titleLimit)
        withinHours = read(.withinHours, withinHours)
        includeDeclined = read(.includeDeclined, includeDeclined)
        extraMeetingDomains = read(.extraMeetingDomains, extraMeetingDomains)
        focusMinutes = read(.focusMinutes, focusMinutes)
        focusBufferMinutes = read(.focusBufferMinutes, focusBufferMinutes)
        focusWritesToCalendar = read(.focusWritesToCalendar, focusWritesToCalendar)
        headsUpEnabled = read(.headsUpEnabled, headsUpEnabled)
        wrapUpEnabled = read(.wrapUpEnabled, wrapUpEnabled)
        nudgeSound = read(.nudgeSound, nudgeSound)
        fullScreenAlert = read(.fullScreenAlert, fullScreenAlert)
        menuBarIconStyle = read(.menuBarIconStyle, menuBarIconStyle)
        calmMode = read(.calmMode, calmMode)
        travelMinutes = read(.travelMinutes, travelMinutes)
        focusOnShortcut = optional(.focusOnShortcut)
        focusOffShortcut = optional(.focusOffShortcut)
        pinnedReminderID = optional(.pinnedReminderID)
    }
}
