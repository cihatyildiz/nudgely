import NudgelyCore
import SwiftUI

/// One shortcut (⌥Space) for everything: type to create an event or reminder, search your
/// calendar, check the time in another city, or run an action.
/// Arrow keys and Return are handled by `QuickAddController`'s key monitor.
struct CommandBarView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focused: Bool

    var body: some View {
        Group {
            if let event = model.commandEditing {
                EditEventView(
                    event: event,
                    onCancel: { model.commandEditing = nil },
                    onSaved: { updated in
                        model.commandEditing = nil
                        model.commandDetail = updated
                    }
                )
            } else if let event = model.commandDetail {
                EventDetailView(
                    event: event,
                    onBack: { closeDetail() },
                    onEdit: { model.commandEditing = $0 }
                )
            } else {
                search
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.regularMaterial)
        .nudgelyButtons()
    }

    private func closeDetail() {
        model.commandDetail = nil
        focused = true
    }

    private var search: some View {
        @Bindable var model = model
        let rows = model.commandRows()
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                TextField(model.quickAddMode == .event
                          ? "Search, create, or try “time in Tokyo”"
                          : "New reminder: “Call the bank tomorrow”",
                          text: $model.quickAddText)
                    .textFieldStyle(.plain)
                    .font(.title2)
                    .focused($focused)
                    .accessibilityLabel("Command bar")
                Picker("Type", selection: $model.quickAddMode) {
                    Text("Event").tag(QuickAddMode.event)
                    Text("Reminder").tag(QuickAddMode.reminder)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .controlSize(.small)
                .accessibilityLabel("Create an event or a reminder")
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 10)

            // Pills only when creating is the top choice; during a search they're noise.
            if rows.first == .create {
                QuickAddPills()
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
            }
            Divider()

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        if model.quickAddText.trimmingCharacters(in: .whitespaces).isEmpty, model.nextUp != nil {
                            sectionTitle("Next up")
                        }
                        ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                            if index == firstActionIndex(rows), model.quickAddText.trimmingCharacters(in: .whitespaces).isEmpty {
                                sectionTitle("Actions")
                            }
                            CommandRowView(row: row, selected: index == model.commandSelection)
                                .id(row.id)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    model.commandSelection = index
                                    Task { await model.perform(row) }
                                }
                                .onHover { inside in
                                    if inside { model.commandSelection = index }
                                }
                        }
                    }
                    .padding(8)
                }
                .scrollIndicators(.never)
                .onChange(of: model.commandSelection) { _, index in
                    guard rows.indices.contains(index) else { return }
                    if reduceMotion {
                        proxy.scrollTo(rows[index].id)
                    } else {
                        withAnimation(.easeOut(duration: 0.1)) { proxy.scrollTo(rows[index].id) }
                    }
                }
            }

            Divider()
            HStack(spacing: 12) {
                if model.quickAddSaved {
                    Label("Saved", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                } else if let error = model.quickAddError {
                    Label(error, systemImage: "exclamationmark.circle").foregroundStyle(.red)
                } else if let message = model.commandMessage {
                    Label(message, systemImage: "checkmark").foregroundStyle(.secondary)
                } else {
                    Text("↑↓ choose · ↩ open · Tab event/reminder · Esc close")
                        .foregroundStyle(.tertiary)
                }
                Spacer()
            }
            .font(.caption)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .onAppear { focused = true }
        .onChange(of: model.quickAddText) { _, _ in model.resetCommandSelection() }
        .onChange(of: model.quickAddMode) { _, _ in model.resetCommandSelection() }
    }

    private func firstActionIndex(_ rows: [CommandRow]) -> Int? {
        rows.firstIndex { if case .action = $0 { return true } else { return false } }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.top, 6)
            .padding(.bottom, 2)
    }
}

private struct CommandRowView: View {
    @Environment(AppModel.self) private var model
    var row: CommandRow
    var selected: Bool

    var body: some View {
        HStack(spacing: 10) {
            icon
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).lineLimit(1)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(selected ? .primary : .secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if let trailing {
                Text(trailing)
                    .font(.callout.monospacedDigit().weight(.semibold))
            }
            if selected {
                Image(systemName: "return")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(selected ? Color.accentColor.opacity(0.18) : .clear)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
    }

    @ViewBuilder
    private var icon: some View {
        switch row {
        case .create:
            Image(systemName: model.quickAddMode == .event ? "calendar.badge.plus" : "plus.circle")
                .foregroundStyle(Color.accentColor)
        case .focus:
            Image(systemName: "timer").foregroundStyle(.purple)
        case .worldTime:
            Image(systemName: "globe").foregroundStyle(.teal)
        case .action(let action):
            Image(systemName: action.symbol).foregroundStyle(.secondary)
        case .event(let event):
            Circle()
                .fill(NudgelyColor.color(hex: event.calendarColorHex))
                .frame(width: 9, height: 9)
        }
    }

    private var title: String {
        switch row {
        case .create:
            let parsed = parsed
            let name = parsed.title.isEmpty ? "Untitled" : parsed.title
            return model.quickAddMode == .event ? "Create event “\(name)”" : "Create reminder “\(name)”"
        case .focus(let request):
            if case .plan(let plan) = model.planFocus(request) {
                return "Start focus · until \(model.clockString(plan.end))"
            }
            return model.focusMessage(model.planFocus(request))
        case .worldTime(let match):
            return "Time in \(match.place)"
        case .action(let action):
            return action.title
        case .event(let event):
            return event.title
        }
    }

    private var subtitle: String? {
        switch row {
        case .create:
            return nil
        case .focus(let request):
            guard case .plan(let plan) = model.planFocus(request) else { return nil }
            let length = DurationText.hoursMinutes(plan.duration)
            if let meeting = plan.limitedBy { return "\(length), ending \(model.settings.focusBufferMinutes) min before \(meeting)" }
            return length
        case .worldTime(let match):
            return describe(match).detail + " · ↩ copies it"
        case .action:
            return nil
        case .event(let event):
            var parts = [when(event)]
            if let calendar = model.calendars.first(where: { $0.id == event.calendarID }) {
                parts.append(calendar.title)
            }
            if model.links(for: event).primary != nil { parts.append("Video call") }
            return parts.joined(separator: " · ")
        }
    }

    private var trailing: String? {
        if case .worldTime(let match) = row { return describe(match).time }
        if case .event(let event) = row, event.end > model.now, !event.isAllDay,
           event.start.timeIntervalSince(model.now) < 24 * 3600 {
            return model.badge(for: event)
        }
        return nil
    }

    private var parsed: ParsedQuickAdd {
        QuickAddParser.parse(model.quickAddText, now: model.now, calendar: model.calendar, mode: model.quickAddMode)
    }

    private func describe(_ match: WorldTimeMatch) -> (time: String, detail: String) {
        WorldTime.describe(match, now: model.now, calendar: model.calendar, use24Hour: model.settings.use24Hour(for: model.calendar))
    }

    private func when(_ event: CalendarEvent) -> String {
        let calendar = model.calendar
        var day = Date.FormatStyle().weekday(.abbreviated).month(.abbreviated).day()
        day.locale = calendar.locale ?? .current
        day.timeZone = calendar.timeZone
        let date: String
        if calendar.isDate(event.start, inSameDayAs: model.now) {
            date = "Today"
        } else if let tomorrow = calendar.date(byAdding: .day, value: 1, to: model.now),
                  calendar.isDate(event.start, inSameDayAs: tomorrow) {
            date = "Tomorrow"
        } else {
            let year = calendar.component(.year, from: event.start)
            date = event.start.formatted(day) + (year == calendar.component(.year, from: model.now) ? "" : " \(year)")
        }
        if event.isAllDay { return "\(date) · All day" }
        return "\(date) · \(model.clockString(event.start))"
    }
}
