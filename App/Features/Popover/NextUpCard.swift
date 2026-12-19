import NudgelyCore
import SwiftUI

/// The top of the popover: today's next (or current) meeting, a live countdown and a big Join button.
/// With nothing left today, it offers to block focus time instead.
struct NextUpCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Group {
            if let focus = model.focus {
                FocusCardContent(session: focus)
            } else if let event = model.nextUp {
                meeting(event)
            } else {
                allClear
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: NudgelyMetrics.cardRadius, style: .continuous)
                .fill(tint.opacity(contrast == .increased ? 0.22 : 0.10))
        }
        .overlay {
            RoundedRectangle(cornerRadius: NudgelyMetrics.cardRadius, style: .continuous)
                .strokeBorder(tint.opacity(contrast == .increased ? 0.8 : 0.25), lineWidth: 1)
        }
    }

    /// Accent blue normally, orange in the last five minutes and while the meeting runs.
    private var tint: Color {
        if let focus = model.focus { return focus.kind == .rest ? .teal : .purple }
        guard let event = model.nextUp else { return .green }
        return event.start.timeIntervalSince(model.now) <= 5 * 60 ? .orange : .accentColor
    }

    private func meeting(_ event: CalendarEvent) -> some View {
        let links = model.links(for: event)
        let started = event.start <= model.now
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(started ? "NOW" : "NEXT UP")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(tint)
                Spacer()
                Text(model.badge(for: event))
                    .font(.callout.weight(.semibold).monospacedDigit())
                    .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                    .animation(reduceMotion ? nil : .default, value: model.now)
            }
            HStack(spacing: 8) {
                CalendarBar(hex: event.calendarColorHex)
                    .frame(height: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(event.title)
                        .font(.headline)
                        .lineLimit(1)
                    HStack(spacing: 4) {
                        if let glyph = EventGlyph.symbol(for: event, links: links) {
                            Image(systemName: glyph).imageScale(.small)
                        }
                        Text(subtitle(event, links: links))
                            .lineLimit(1)
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                if links.primary != nil {
                    Button {
                        model.join(event)
                    } label: {
                        Label("Join", systemImage: "video.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(tint)
                    .help("Join (⌘⇧J)")
                    .symbolEffect(.bounce, value: reduceMotion ? false : started)
                    .axName("Join \(event.title)")
                }
            }
            if !started {
                TimeLeftBar(fraction: min(1, event.start.timeIntervalSince(model.now) / 3600), tint: tint)
            }
            if !started, let fits = focusFits(before: event) {
                Button {
                    model.statusMessage = model.startFocus(.until(event.start))
                } label: {
                    Label("Focus until \(model.clockString(fits))", systemImage: "timer")
                }
                .controlSize(.small)
                .help("A focus session that ends \(model.settings.focusBufferMinutes) min before \(event.title)")
                .axName("Focus until \(model.clockString(fits))")
            }
            let docs = Array(links.secondary.prefix(3))
            if !docs.isEmpty {
                HStack(spacing: 6) {
                    ForEach(docs, id: \.url) { link in
                        Link(destination: link.url) {
                            Label(linkTitle(link), systemImage: "doc.text")
                                .lineLimit(1)
                        }
                        .font(.caption)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.quaternary, in: Capsule())
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(started ? "Now: \(event.title)" : "Next up: \(event.title), \(model.badge(for: event))")
    }

    private var allClear: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.seal.fill")
                .font(.title2)
                .foregroundStyle(.green)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("No more meetings today")
                    .font(.headline)
                Text("Good time for deep work.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            Button {
                model.statusMessage = model.startFocus(.standard)
            } label: {
                Label("Focus \(model.settings.focusMinutes) min", systemImage: "timer")
            }
            .controlSize(.small)
            .axName("Start a focus session")
        }
    }

    /// When a focus session before this meeting would end, if there's at least 15 minutes for one.
    private func focusFits(before event: CalendarEvent) -> Date? {
        guard event.start.timeIntervalSince(model.now) >= 20 * 60,
              case .plan(let plan) = model.planFocus(.until(event.start)),
              plan.duration >= 15 * 60 else { return nil }
        return plan.end
    }

    private func subtitle(_ event: CalendarEvent, links: DetectedMeetingLinks) -> String {
        var parts = ["\(model.clockString(event.start))–\(model.clockString(event.end))"]
        if let primary = links.primary {
            parts.append(EventGlyph.serviceName(primary.service))
        } else if let location = event.location, !location.isEmpty, !location.contains("://") {
            parts.append(location)
        }
        return parts.joined(separator: " · ")
    }

    private func linkTitle(_ link: MeetingLink) -> String {
        let host = link.url.host?.lowercased() ?? ""
        if host.contains("docs.google.com") { return "Google Doc" }
        if host.contains("notion.so") { return "Notion" }
        if host.contains("figma.com") { return "Figma" }
        if host.contains("github.com") { return "GitHub" }
        return host.replacingOccurrences(of: "www.", with: "")
    }
}

/// A thin bar for "time left until the next thing": full an hour or more ahead, empty at the start.
struct TimeLeftBar: View {
    var fraction: Double
    var tint: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule().fill(tint.opacity(0.8)).frame(width: max(3, proxy.size.width * fraction))
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }
}

/// The card while a focus session or break runs: what it's for, a live countdown, and controls.
private struct FocusCardContent: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var session: FocusSession

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let tint: Color = session.kind == .rest ? .teal : .purple
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(session.kind == .rest ? "BREAK" : "FOCUS")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(tint)
                    Spacer()
                    Text(session.isRunning ? countdown(at: context.date) : "Time's up")
                        .font(.title3.weight(.semibold).monospacedDigit())
                        .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                }
                Text(headline)
                    .font(.headline)
                    .lineLimit(1)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                TimeLeftBar(fraction: session.fractionLeft(at: context.date), tint: tint)
                HStack(spacing: 6) {
                    if session.kind == .focus {
                        Button("+5 min") { model.statusMessage = model.extendFocus(minutes: 5) }
                            .axName("Add 5 minutes")
                        if !session.isRunning {
                            Button("5 min break") { model.startBreak(minutes: 5) }
                                .axName("Take a 5 minute break")
                        }
                    } else if !session.isRunning {
                        Button("Focus again") { model.statusMessage = model.startFocus(.standard) }
                            .axName("Start another focus session")
                    }
                    Spacer()
                    Button(session.isRunning ? "Stop" : "Done") { model.stopFocus() }
                        .axName(session.kind == .rest ? "End break" : "Stop focusing")
                }
                .controlSize(.small)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("\(session.kind == .rest ? "Break" : "Focus"), \(countdown(at: context.date)) left")
        }
    }

    private var headline: String {
        if session.kind == .rest { return "Stand up, stretch, get some water" }
        return session.title ?? "Focus session"
    }

    private var detail: String {
        var text = "Until \(model.clockString(session.end))"
        if let meeting = session.limitedBy { text += " · before \(meeting)" }
        if session.eventID != nil { text += " · on your calendar" }
        return text
    }

    /// "18:42" under an hour, so the seconds visibly move; "1:05:00" above.
    private func countdown(at now: Date) -> String {
        let seconds = Int(session.remaining(at: now))
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        let secs = seconds % 60
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, secs) : String(format: "%d:%02d", minutes, secs)
    }
}
