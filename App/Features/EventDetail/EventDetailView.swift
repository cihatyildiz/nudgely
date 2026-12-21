import NudgelyCore
import SwiftUI

struct EventDetailView: View {
    @Environment(AppModel.self) private var model
    var event: CalendarEvent
    /// Defaults close the popover's detail screen; the command bar passes its own.
    var onBack: (() -> Void)?
    var onEdit: ((CalendarEvent) -> Void)?
    @State private var confirmDelete = false

    private func back() {
        if let onBack { onBack() } else { model.detail = nil }
    }

    private func edit() {
        if let onEdit { onEdit(event) } else { model.editing = event }
    }

    var body: some View {
        let links = model.links(for: event)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Button("Back", systemImage: "chevron.left") { back() }
                    .labelStyle(.iconOnly)
                    .axName("Back")
                Text(event.title)
                    .font(.headline)
                    .lineLimit(3)
                    .textSelection(.enabled)
                Spacer()
                if model.canModify(event) {
                    Button("Edit", systemImage: "pencil") { edit() }
                        .keyboardShortcut("e", modifiers: .command)
                        .help("Edit (⌘E)")
                        .axName("Edit event")
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Label(when, systemImage: "clock")
                    .font(.subheadline.monospacedDigit())
                HStack(spacing: 6) {
                    Circle()
                        .fill(NudgelyColor.color(hex: event.calendarColorHex))
                        .frame(width: 8, height: 8)
                        .accessibilityHidden(true)
                    Text(calendarTitle)
                    if event.myStatus == .tentative { Text("· Maybe") }
                    if event.myStatus == .pending { Text("· Not answered") }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                if model.overlapIDs.contains(event.id) {
                    Label("Overlaps another meeting", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }

            if let location = event.location, !location.isEmpty, !isJustALink(location, links: links) {
                Button {
                    model.copy(location)
                } label: {
                    Label(location, systemImage: "mappin.and.ellipse")
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                .buttonStyle(.plain)
                .help("Copy location")
                .axName("Copy location \(location)")
            }

            if !event.isAllDay {
                TravelTimePicker(event: event)
            }

            if links.primary != nil {
                HStack {
                    Button {
                        model.join(event)
                    } label: {
                        Label("Join \(links.primary.map { EventGlyph.serviceName($0.service) } ?? "")", systemImage: "video.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .axName("Join")
                    Button("Copy link", systemImage: "link") {
                        if let url = links.primary?.url { model.copy(url.absoluteString) }
                    }
                    .axName("Copy meeting link")
                }
            }

            if !links.secondary.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Links").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    ForEach(links.secondary, id: \.url) { link in
                        Link(destination: link.url) {
                            Label(link.url.absoluteString, systemImage: "doc.text")
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                }
                .font(.caption)
            }

            if let notes = event.notes?.trimmingCharacters(in: .whitespacesAndNewlines), !notes.isEmpty {
                ScrollView {
                    Text(NotesText.attributed(notes))
                        .font(.callout)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 160)
            }

            Spacer()

            HStack {
                Button("Open in Calendar", systemImage: "calendar") {
                    model.service.openInCalendarApp(eventIdentifier: event.eventIdentifier)
                }
                .axName("Open in Calendar")
                Spacer()
                if model.canModify(event) {
                    Button("Delete", systemImage: "trash", role: .destructive) { confirmDelete = true }
                        .axName("Delete event")
                }
            }
            .controlSize(.small)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onExitCommand { back() }
        .confirmationDialog("Delete “\(event.title)”?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                Task {
                    await model.delete(event)
                    back()
                }
            }
            .axName("Confirm deleting \(event.title)")
            Button("Cancel", role: .cancel) {}
                .axName("Keep \(event.title)")
        }
    }

    /// "Today · 9:30–9:45", "Mon, Dec 21 · 9:30–9:45", or a range of dates for multi-day events.
    private var when: String {
        let calendar = model.calendar
        let dayFormat = Date.FormatStyle(date: .abbreviated, time: .omitted)
            .weekday(.abbreviated).locale(calendar.locale ?? .current)
        func day(_ date: Date) -> String {
            if calendar.isDate(date, inSameDayAs: model.now) { return "Today" }
            if let tomorrow = calendar.date(byAdding: .day, value: 1, to: model.now),
               calendar.isDate(date, inSameDayAs: tomorrow) { return "Tomorrow" }
            var style = dayFormat
            style.timeZone = calendar.timeZone
            return date.formatted(style)
        }
        if event.isAllDay {
            let lastDay = event.end.addingTimeInterval(-1)
            if calendar.isDate(event.start, inSameDayAs: lastDay) { return "\(day(event.start)) · All day" }
            return "\(day(event.start)) – \(day(lastDay)) · All day"
        }
        let times = "\(model.clockString(event.start))–\(model.clockString(event.end))"
        if calendar.isDate(event.start, inSameDayAs: event.end.addingTimeInterval(-1)) {
            return "\(day(event.start)) · \(times)"
        }
        return "\(day(event.start)) \(model.clockString(event.start)) – \(day(event.end)) \(model.clockString(event.end))"
    }

    /// Invites often put the meeting URL in the location field. It's already shown as Join.
    private func isJustALink(_ location: String, links: DetectedMeetingLinks) -> Bool {
        let trimmed = location.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.lowercased().hasPrefix("http") || trimmed.contains("://") else { return false }
        return links.primary != nil || !links.secondary.isEmpty
    }

    private var calendarTitle: String {
        model.calendars.first { $0.id == event.calendarID }?.title ?? "Calendar"
    }
}

/// Event notes with web links made clickable.
enum NotesText {
    static func attributed(_ notes: String) -> AttributedString {
        var text = AttributedString(notes)
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return text }
        let range = NSRange(notes.startIndex..<notes.endIndex, in: notes)
        for match in detector.matches(in: notes, range: range) {
            guard let url = match.url,
                  let swiftRange = Range(match.range, in: notes),
                  let lower = AttributedString.Index(swiftRange.lowerBound, within: text),
                  let upper = AttributedString.Index(swiftRange.upperBound, within: text) else { continue }
            text[lower..<upper].link = MeetingLinkDetector.unwrap(url)
        }
        return text
    }
}

/// "Travel time" for in-person meetings: Nudgely then says "leave in 5 min" and "time to leave"
/// instead of "wrap up". Saved per series, so a weekly meeting remembers it.
private struct TravelTimePicker: View {
    @Environment(AppModel.self) private var model
    var event: CalendarEvent
    private let choices = [0, 5, 10, 15, 20, 30, 45, 60, 90]

    var body: some View {
        let current = model.settings.travelMinutes[event.eventIdentifier] ?? 0
        Menu {
            ForEach(choices, id: \.self) { minutes in
                Button {
                    var all = model.settings.travelMinutes
                    all[event.eventIdentifier] = minutes == 0 ? nil : minutes
                    model.settings.travelMinutes = all
                } label: {
                    if minutes == current {
                        Label(label(minutes), systemImage: "checkmark")
                    } else {
                        Text(label(minutes))
                    }
                }
                .axName("Travel time: \(label(minutes))")
            }
        } label: {
            Label(current == 0 ? "Add travel time" : "Travel \(current) min · leave by \(model.clockString(event.start.addingTimeInterval(TimeInterval(-current * 60))))",
                  systemImage: "figure.walk")
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .font(.caption)
        .help("Get a heads-up when it's time to leave")
        .accessibilityLabel(current == 0 ? "Add travel time" : "Travel time \(current) minutes")
    }

    private func label(_ minutes: Int) -> String {
        minutes == 0 ? "No travel" : "\(minutes) min"
    }
}
