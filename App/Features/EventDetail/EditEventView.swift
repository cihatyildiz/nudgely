import NudgelyCore
import SwiftUI

/// Edits an event's title, time, calendar, location and notes. Repeating events ask
/// whether the change is for this occurrence or this and the ones after it.
struct EditEventView: View {
    @Environment(AppModel.self) private var model
    var event: CalendarEvent
    var onCancel: () -> Void
    var onSaved: (CalendarEvent) -> Void

    @State private var title: String
    @State private var start: Date
    @State private var end: Date
    @State private var isAllDay: Bool
    @State private var calendarID: String
    @State private var location: String
    @State private var notes: String
    @State private var askSpan = false
    @State private var saving = false
    @FocusState private var titleFocused: Bool

    init(event: CalendarEvent, onCancel: @escaping () -> Void, onSaved: @escaping (CalendarEvent) -> Void) {
        self.event = event
        self.onCancel = onCancel
        self.onSaved = onSaved
        _title = State(initialValue: event.title)
        _start = State(initialValue: event.start)
        // All-day events end at the next midnight in the app; the picker shows the last day.
        _end = State(initialValue: event.isAllDay ? event.end.addingTimeInterval(-1) : event.end)
        _isAllDay = State(initialValue: event.isAllDay)
        _calendarID = State(initialValue: event.calendarID)
        _location = State(initialValue: event.location ?? "")
        _notes = State(initialValue: event.notes ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button("Cancel", action: onCancel)
                    .keyboardShortcut(.cancelAction)
                    .axName("Cancel editing")
                Spacer()
                Text("Edit event").font(.headline)
                Spacer()
                Button("Save") { requestSave() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut("s", modifiers: .command)
                    .disabled(saving)
                    .axName("Save changes")
            }

            TextField("Title", text: $title)
                .textFieldStyle(.roundedBorder)
                .font(.title3)
                .focused($titleFocused)
                .onSubmit { requestSave() }

            Toggle("All day", isOn: $isAllDay)
            DatePicker("Starts", selection: $start, displayedComponents: isAllDay ? [.date] : [.date, .hourAndMinute])
            DatePicker("Ends", selection: $end, in: start..., displayedComponents: isAllDay ? [.date] : [.date, .hourAndMinute])

            HStack(spacing: 6) {
            Circle()
                .fill(NudgelyColor.color(hex: model.calendars.first { $0.id == calendarID }?.colorHex ?? event.calendarColorHex))
                .frame(width: 10, height: 10)
                .accessibilityHidden(true)
            Picker("Calendar", selection: $calendarID) {
                // Menu pickers drop colors on macOS, so the calendar's color is shown beside the menu instead.
                ForEach(model.calendars.filter { $0.allowsModifications || $0.id == event.calendarID }) { calendar in
                    Text(calendar.title).tag(calendar.id)
                }
            }
            }

            TextField("Location", text: $location)
                .textFieldStyle(.roundedBorder)
            TextField("Notes", text: $notes, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(3...8)

            if event.hasAttendees {
                Label("Guests get the change from your calendar provider. To add or remove guests, use Open in Calendar.", systemImage: "person.2")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let error = model.editError {
                Label(error, systemImage: "exclamationmark.circle")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            model.editError = nil
            titleFocused = true
        }
        // Moving the start keeps the length of the event.
        .onChange(of: start) { old, new in
            end = end.addingTimeInterval(new.timeIntervalSince(old))
        }
        .confirmationDialog("This is a repeating event.", isPresented: $askSpan, titleVisibility: .visible) {
            Button("Change only this event") { save(futureEvents: false) }
                .axName("Save changes to this event only")
            Button("Change this and future events") { save(futureEvents: true) }
                .axName("Save changes to this and future events")
            Button("Cancel", role: .cancel) {}
                .axName("Cancel changes to recurring event")
        }
    }

    private func requestSave() {
        if event.isRecurring {
            askSpan = true
        } else {
            save(futureEvents: false)
        }
    }

    private func save(futureEvents: Bool) {
        let calendar = model.calendar
        let edit = EventEdit(
            title: title,
            start: isAllDay ? calendar.startOfDay(for: start) : start,
            end: isAllDay
                ? (calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: end)) ?? end)
                : end,
            isAllDay: isAllDay,
            calendarID: calendarID,
            location: location,
            notes: notes
        )
        saving = true
        Task {
            let updated = await model.saveEdit(event, edit: edit, futureEvents: futureEvents)
            saving = false
            if let updated { onSaved(updated) }
        }
    }
}
