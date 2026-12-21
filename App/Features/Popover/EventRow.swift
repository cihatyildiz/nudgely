import NudgelyCore
import SwiftUI

struct EventRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var event: CalendarEvent
    var entryID: String
    var isFocused: Bool
    var focus: FocusState<String?>.Binding
    var onArrow: (Int) -> Void
    @State private var confirmDelete = false

    var body: some View {
        let past = event.end <= model.now && !event.isAllDay
        let links = model.links(for: event)
        let overlaps = model.overlapIDs.contains(event.id) && !past
        HStack(spacing: 8) {
            Button {
                model.detail = event
            } label: {
                HStack(spacing: 8) {
                    CalendarBar(hex: event.calendarColorHex)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(event.title)
                            .font(.body)
                            .lineLimit(1)
                        HStack(spacing: 4) {
                            if let glyph = EventGlyph.symbol(for: event, links: links) {
                                Image(systemName: glyph)
                                    .imageScale(.small)
                                    .accessibilityHidden(true)
                            }
                            Text(model.badge(for: event))
                                .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                            if overlaps {
                                Text("· Overlaps")
                                    .foregroundStyle(.orange)
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .animation(reduceMotion ? nil : .default, value: model.now)
                    }
                    Spacer(minLength: 4)
                    if !event.isAllDay {
                        Text(time)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .axName(rowLabel(overlaps: overlaps))
            .focused(focus, equals: entryID)
            .onKeyPress(.upArrow) { onArrow(-1); return .handled }
            .onKeyPress(.downArrow) { onArrow(1); return .handled }

            if links.primary != nil && !past {
                Button("Join") { model.join(event) }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .axName("Join \(event.title)")
                    .onKeyPress(.upArrow) { onArrow(-1); return .handled }
                    .onKeyPress(.downArrow) { onArrow(1); return .handled }
            }
        }
        .nudgelyCard()
        .overlay {
            if isFocused {
                RoundedRectangle(cornerRadius: NudgelyMetrics.cardRadius, style: .continuous)
                    .strokeBorder(Color.accentColor, lineWidth: contrast == .increased ? 2 : 1)
            }
        }
        .opacity(past ? (contrast == .increased ? 0.8 : 0.45) : 1)
        .id(entryID)
        .contextMenu {
            if links.primary != nil {
                Button("Join") { model.join(event) }
                    .axName("Join meeting \(event.title)")
                Button("Copy meeting link") { copyLink() }
                    .axName("Copy meeting link for \(event.title)")
            }
            Button("Open in Calendar") { model.service.openInCalendarApp(eventIdentifier: event.eventIdentifier) }
                .axName("Open \(event.title) in Calendar")
            if model.canModify(event) {
                Divider()
                Button("Delete…", role: .destructive) { confirmDelete = true }
                    .axName("Delete \(event.title)…")
            }
        }
        .confirmationDialog("Delete “\(event.title)”?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { Task { await model.delete(event) } }
                .axName("Confirm deletion of \(event.title)")
            Button("Cancel", role: .cancel) {}
                .axName("Cancel deletion of \(event.title)")
        }
    }

    private func rowLabel(overlaps: Bool) -> String {
        let base = event.isAllDay
            ? "\(event.title), all day"
            : "\(event.title), \(time), \(model.badge(for: event))"
        return overlaps ? base + ", overlaps another meeting" : base
    }

    private var time: String {
        "\(model.clockString(event.start))–\(model.clockString(event.end))"
    }

    private func copyLink() {
        guard let url = model.links(for: event).primary?.url else { return }
        model.copy(url.absoluteString)
    }
}

/// SF Symbols for what kind of event a row is. Generic symbols, not service logos.
enum EventGlyph {
    static func symbol(for event: CalendarEvent, links: DetectedMeetingLinks) -> String? {
        if links.primary != nil { return "video.fill" }
        if let location = event.location, !location.trimmingCharacters(in: .whitespaces).isEmpty { return "mappin.and.ellipse" }
        return nil
    }

    static func serviceName(_ service: MeetingService) -> String {
        switch service {
        case .zoom: return "Zoom"
        case .googleMeet: return "Google Meet"
        case .teams: return "Teams"
        case .webex: return "Webex"
        case .other(let host): return host
        }
    }
}
