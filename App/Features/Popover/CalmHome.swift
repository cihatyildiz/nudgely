import NudgelyCore
import SwiftUI

/// Now / Next mode: a calm view for overwhelm days. Just what's happening now, what comes
/// after it, and one task you chose. The full day is one click away.
struct CalmHome: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HeaderView()
            // The card labels itself (NOW, FOCUS or BREAK), so this section has no title of its own.
            if model.focus == nil, model.nextUp.map({ $0.start > model.now }) ?? true {
                NothingNow()
            } else {
                NextUpCard()
            }
            section("Next") {
                if let next = following {
                    NextLine(event: next)
                } else {
                    Text("Nothing else today")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            section("One thing") {
                OneThing()
            }
            Spacer(minLength: 0)
            if let message = model.statusMessage {
                Text(message).font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Button {
                    model.settings.calmMode = false
                } label: {
                    Label("Show the full day", systemImage: "list.bullet.rectangle")
                }
                .axName("Show the full day")
                Spacer()
                Button("Quit") { model.quit() }
                    .axName("Quit Nudgely")
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    /// The first meeting still ahead today. "Now" shows the current meeting, a focus session,
    /// or "nothing right now", so this is always the next thing to come.
    private var following: CalendarEvent? {
        let today = model.calendar.startOfDay(for: model.now)
        let tomorrow = model.calendar.date(byAdding: .day, value: 1, to: today) ?? today
        return model.shownEvents
            .filter { !$0.isAllDay && $0.myStatus != .declined && $0.start > model.now && $0.start < tomorrow }
            .min { $0.start < $1.start }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }
}

/// "Nothing right now" with how long until the next thing, and a focus session that fits.
private struct NothingNow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "leaf.fill")
                .font(.title2)
                .foregroundStyle(.green)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Nothing right now")
                    .font(.headline)
                Text(freeText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            Button {
                model.statusMessage = model.startFocus(model.nextUp.map { .until($0.start) } ?? .standard)
            } label: {
                Label("Focus", systemImage: "timer")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .axName("Start a focus session")
        }
        .nudgelyCard()
    }

    private var freeText: String {
        guard let next = model.nextUp else { return "No more meetings today" }
        return "\(DurationText.hoursMinutes(next.start.timeIntervalSince(model.now))) until \(next.title)"
    }
}

private struct NextLine: View {
    @Environment(AppModel.self) private var model
    var event: CalendarEvent

    var body: some View {
        HStack(spacing: 8) {
            CalendarBar(hex: event.calendarColorHex)
                .frame(height: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(event.title).lineLimit(1)
                Text("\(model.clockString(event.start)) · \(model.badge(for: event))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if model.links(for: event).primary != nil {
                Button("Join") { model.join(event) }
                    .controlSize(.small)
                    .axName("Join \(event.title)")
            }
        }
        .nudgelyCard()
    }
}

/// The single task pinned for today: check it off or focus on it. Picking one is a menu of open reminders.
private struct OneThing: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let reminder = pinned {
            HStack(spacing: 8) {
                Button("Complete \(reminder.title)", systemImage: "circle") {
                    Task {
                        await model.toggle(reminder)
                        model.settings.pinnedReminderID = nil
                    }
                }
                .axName("Complete \(reminder.title)")
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                Text(reminder.title).lineLimit(2)
                Spacer(minLength: 4)
                Button {
                    model.statusMessage = model.startFocus(.standard, title: reminder.title)
                } label: {
                    Label("Focus", systemImage: "timer")
                }
                .controlSize(.small)
                .disabled(model.focus != nil)
                .axName("Focus on \(reminder.title)")
                Button("Unpin", systemImage: "pin.slash") { model.settings.pinnedReminderID = nil }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .axName("Unpin")
            }
            .nudgelyCard()
        } else if !model.settings.remindersEnabled {
            Text("Turn on Reminders in Settings to pin one task for today.")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else if open.isEmpty {
            Text("No open reminders. Enjoy the quiet.")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else {
            Menu {
                ForEach(open.prefix(12)) { reminder in
                    Button(reminder.title) { model.settings.pinnedReminderID = reminder.id }
                        .axName("Pin \(reminder.title) for today")
                }
            } label: {
                Label("Pick one thing for today", systemImage: "pin")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .accessibilityLabel("Pick one reminder to focus on today")
        }
    }

    private var pinned: ReminderItem? {
        guard let id = model.settings.pinnedReminderID else { return nil }
        return model.reminders.first { $0.id == id && !$0.isCompleted }
    }

    private var open: [ReminderItem] {
        model.reminders
            .filter { reminder in
                !reminder.isCompleted && (model.settings.visibleReminderListIDs?.contains(reminder.listID) ?? true)
            }
            .sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
    }
}
