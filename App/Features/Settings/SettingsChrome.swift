import AppKit
import NudgelyCore
import SwiftUI

/// The pages of the Settings window, in sidebar order.
enum SettingsPane: String, CaseIterable, Identifiable {
    case general, calendars, alerts, focus, availability, reminders, shortcuts, about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "General"
        case .calendars: return "Calendars"
        case .alerts: return "Meeting Alerts"
        case .focus: return "Focus & Flow"
        case .availability: return "Availability"
        case .reminders: return "Reminders"
        case .shortcuts: return "Keyboard Shortcuts"
        case .about: return "About Nudgely"
        }
    }

    var subtitle: String {
        switch self {
        case .general: return "How Nudgely looks in your menu bar, and when it starts."
        case .calendars: return "Which calendars appear, and where new events go."
        case .alerts: return "The heads-up before a meeting, with one-click Join."
        case .focus: return "Focus sessions, gentle nudges and visual time."
        case .availability: return "Your working hours, for free slots and “Copy availability”."
        case .reminders: return "Apple Reminders next to your events."
        case .shortcuts: return "Keys that work from any app."
        case .about: return "Version, privacy and credits."
        }
    }

    var symbol: String {
        switch self {
        case .general: return "gearshape.fill"
        case .calendars: return "calendar"
        case .alerts: return "bell.badge.fill"
        case .focus: return "timer"
        case .availability: return "clock.badge.checkmark.fill"
        case .reminders: return "checklist"
        case .shortcuts: return "command"
        case .about: return "info"
        }
    }

    var color: Color {
        switch self {
        case .general: return .gray
        case .calendars: return .red
        case .alerts: return .orange
        case .focus: return .purple
        case .availability: return .green
        case .reminders: return .blue
        case .shortcuts: return .indigo
        case .about: return .teal
        }
    }

    /// Extra words the sidebar search matches, so "dnd" finds Focus and "24" finds General.
    var keywords: [String] {
        switch self {
        case .general: return ["menu bar", "login", "startup", "week", "time format", "24-hour", "12-hour", "icon", "title"]
        case .calendars: return ["default", "hide", "declined", "google", "icloud", "outlook", "exchange"]
        case .alerts: return ["notification", "sound", "lead", "zoom", "meet", "teams", "domains", "join", "skip"]
        case .focus: return ["pomodoro", "timer", "nudge", "wrap up", "travel", "leave", "full screen", "dnd", "do not disturb", "calm", "now next", "disc", "adhd"]
        case .availability: return ["working hours", "work", "free", "slots", "buffer", "time zone", "copy"]
        case .reminders: return ["todo", "tasks", "lists"]
        case .shortcuts: return ["keys", "hotkey", "command bar", "option space"]
        case .about: return ["version", "privacy", "credits"]
        }
    }

    func matches(_ query: String) -> Bool {
        let words = TextFolding.words(query)
        guard !words.isEmpty else { return true }
        let haystack = TextFolding.fold(([title, subtitle] + keywords).joined(separator: " "))
        return words.allSatisfy { haystack.contains($0) }
    }
}

/// A rounded, colored square with a white symbol, like the icons in System Settings.
struct IconTile: View {
    var symbol: String
    var color: Color
    var size: CGFloat = 22

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
            .fill(LinearGradient(colors: [color.opacity(0.85), color], startPoint: .top, endPoint: .bottom))
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.55, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(0.12), radius: 0.5, y: 0.5)
            .accessibilityHidden(true)
    }
}

/// The big icon, title and one-line description at the top of each page.
struct PaneHeader: View {
    var pane: SettingsPane

    var body: some View {
        HStack(spacing: 14) {
            IconTile(symbol: pane.symbol, color: pane.color, size: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(pane.title)
                    .font(.title2.weight(.bold))
                Text(pane.subtitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 28)
        .padding(.top, 22)
        .padding(.bottom, 4)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// A slice of a dark menu bar showing exactly what Nudgely will put there with these settings.
struct MenuBarPreview: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 0) {
            Spacer()
            HStack(spacing: 14) {
                Image(systemName: "wifi").opacity(0.55)
                Image(systemName: "battery.75percent").opacity(0.55)
                HStack(spacing: 4) {
                    Image(nsImage: icon)
                        .renderingMode(.template)
                    if let text {
                        Text(text)
                            .font(.system(size: 13).monospacedDigit())
                    }
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                Text(model.now.formatted(.dateTime.weekday(.abbreviated).hour().minute()))
                    .font(.system(size: 13))
                    .opacity(0.55)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
        }
        .frame(height: 28)
        .background {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(LinearGradient(colors: [Color(white: 0.16), Color(white: 0.10)], startPoint: .top, endPoint: .bottom))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Menu bar preview: \(text ?? "icon only")")
    }

    private var icon: NSImage {
        if model.settings.menuBarIconStyle == .timeDisc {
            return MenuBarIcon.disc(fraction: 0.6)
        }
        return MenuBarIcon.image(day: model.calendar.component(.day, from: model.now), urgent: false)
    }

    /// Exactly what the menu bar shows now. With nothing coming up, a sample "Standup" 25 minutes away,
    /// built by the same maker so the format matches.
    private var text: String? {
        let settings = model.settings
        if settings.menuBarStyle == .icon { return nil }
        if let text = model.menuBar.text { return text }
        let start = model.now.addingTimeInterval(25 * 60)
        let sample = CalendarEvent(
            id: "preview-sample",
            eventIdentifier: "preview-sample",
            title: "Standup",
            start: start,
            end: start.addingTimeInterval(15 * 60),
            isAllDay: false,
            calendarID: "preview",
            calendarColorHex: "#888888",
            location: nil,
            notes: nil,
            url: nil,
            myStatus: .accepted,
            hasAttendees: false
        )
        return MenuBarContentMaker.make(
            events: [sample],
            now: model.now,
            calendar: model.calendar,
            style: settings.menuBarStyle,
            withinHours: 1,
            titleLimit: settings.titleLimit
        ).text
    }
}

/// Working hours on a 24-hour track, with the days that count as work days.
struct WorkHoursBar: View {
    var startMinutes: Int
    var endMinutes: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            GeometryReader { proxy in
                let width = proxy.size.width
                let start = width * CGFloat(startMinutes) / 1440
                let end = width * CGFloat(endMinutes) / 1440
                ZStack(alignment: .leading) {
                    Capsule().fill(.quaternary)
                    Capsule()
                        .fill(LinearGradient(colors: [.green.opacity(0.7), .green], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(4, end - start))
                        .offset(x: start)
                }
            }
            .frame(height: 10)
            HStack {
                ForEach(["0", "6", "12", "18", "24"], id: \.self) { mark in
                    Text(mark).font(.caption2.monospacedDigit()).foregroundStyle(.tertiary)
                    if mark != "24" { Spacer() }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Working hours bar")
    }
}

/// The real macOS sidebar material behind the settings sidebar.
struct SidebarBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .sidebar
        view.blendingMode = .behindWindow
        view.state = .followsWindowActiveState
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

/// A row with a calendar or list color, its name, a read-only badge, and a switch.
struct ColorToggleRow: View {
    var title: String
    var colorHex: String
    var badge: String?
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: 8) {
                Circle()
                    .fill(NudgelyColor.color(hex: colorHex))
                    .frame(width: 10, height: 10)
                    .accessibilityHidden(true)
                Text(title)
                if let badge {
                    Text(badge)
                        .font(.caption2.weight(.medium))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(.quaternary, in: Capsule())
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

/// A key cap, e.g. ⌥ or Space, for showing shortcuts.
struct KeyCap: View {
    var text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .medium, design: .rounded))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(.background)
                    .shadow(color: .black.opacity(0.18), radius: 0, y: 1)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(.quaternary)
            }
    }
}
