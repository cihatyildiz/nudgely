import NudgelyCore
import SwiftUI

struct ReminderRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorSchemeContrast) private var contrast
    var reminder: ReminderItem
    var overdue: Bool
    var entryID: String
    var isFocused: Bool
    var focus: FocusState<String?>.Binding
    var onArrow: (Int) -> Void

    var body: some View {
        HStack(spacing: 8) {
            CalendarBar(hex: reminder.listColorHex)
            Button(checkboxTitle, systemImage: reminder.isCompleted ? "checkmark.circle.fill" : "circle") {
                Task { await model.toggle(reminder) }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .axName(checkboxTitle)
            .focused(focus, equals: entryID)
            .onKeyPress(.upArrow) { onArrow(-1); return .handled }
            .onKeyPress(.downArrow) { onArrow(1); return .handled }
            VStack(alignment: .leading, spacing: 2) {
                Text(reminder.title).lineLimit(1)
                if overdue {
                    Text("Overdue").font(.caption).foregroundStyle(.red)
                }
            }
            Spacer()
            if let due = reminder.due, reminder.hasDueTime, !overdue || model.calendar.isDate(due, inSameDayAs: model.now) {
                Text(model.clockString(due))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(overdue ? .red : .secondary)
            }
        }
        .nudgelyCard()
        .overlay {
            if isFocused {
                RoundedRectangle(cornerRadius: NudgelyMetrics.cardRadius, style: .continuous)
                    .strokeBorder(Color.accentColor, lineWidth: contrast == .increased ? 2 : 1)
            }
        }
        .id(entryID)
        .accessibilityAction(named: Text("Block time")) { model.beginBlock(reminder: reminder) }
        .contextMenu {
            Button("Focus on this now") {
                model.statusMessage = model.startFocus(.standard, title: reminder.title)
            }
            .axName("Focus on \(reminder.title) now")
            Button(model.settings.pinnedReminderID == reminder.id ? "Unpin as today's one thing" : "Pin as today's one thing") {
                model.settings.pinnedReminderID = model.settings.pinnedReminderID == reminder.id ? nil : reminder.id
            }
            .axName(model.settings.pinnedReminderID == reminder.id ? "Unpin \(reminder.title)" : "Pin \(reminder.title) for today")
            Divider()
            Button("Block time for this…") { model.beginBlock(reminder: reminder) }
                .axName("Block time for \(reminder.title)…")
        }
    }

    private var checkboxTitle: String {
        reminder.isCompleted ? "Mark \(reminder.title) incomplete" : "Complete \(reminder.title)"
    }
}

struct UndoToast: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let reminder = model.undoReminder {
            HStack {
                Text("Completed \(reminder.title)")
                    .lineLimit(1)
                Spacer()
                Button("Undo") { Task { await model.undoComplete() } }
                    .axName("Undo completing \(reminder.title)")
            }
            .font(.caption)
            .padding(8)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: NudgelyMetrics.cardRadius, style: .continuous))
        }
    }
}
