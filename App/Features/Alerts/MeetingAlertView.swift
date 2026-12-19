import NudgelyCore
import SwiftUI

struct MeetingAlertView: View {
    var event: CalendarEvent
    /// "9:30–9:45", already formatted with the user's 12/24-hour choice.
    var timeText: String
    var serviceName: String?
    var canJoin: Bool
    var onJoin: () -> Void
    var onSnooze: (Int) -> Void
    var onDismiss: () -> Void
    @State private var shownAt = Date()
    /// The panel appears without taking the keyboard, so the shortcuts only work once it's clicked.
    @Environment(\.controlActiveState) private var activeState

    private var keyHint: String {
        guard activeState == .key else { return "Click the alert to use the keyboard" }
        return canJoin ? "↩ Join · 1 or 5 to snooze · Esc to dismiss" : "1 or 5 to snooze · Esc to dismiss"
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            HStack(alignment: .top, spacing: 10) {
                CalendarBar(hex: event.calendarColorHex)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: canJoin ? "video.fill" : "bell.fill")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        Text(event.title)
                            .font(.headline)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        CountdownRing(progress: progress(at: context.date))
                    }
                    Text(subtitle(at: context.date))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        if canJoin {
                            Button("Join", action: onJoin)
                                .buttonStyle(.borderedProminent)
                                .keyboardShortcut(.defaultAction)
                                .axName("Join \(event.title)")
                        }
                        Button("Snooze 1m") { onSnooze(1) }
                            .keyboardShortcut("1", modifiers: [])
                            .axName("Snooze 1 minute")
                        Button("Snooze 5m") { onSnooze(5) }
                            .keyboardShortcut("5", modifiers: [])
                            .axName("Snooze 5 minutes")
                        Spacer(minLength: 0)
                        Button("Dismiss", action: onDismiss)
                            .keyboardShortcut(.cancelAction)
                            .axName("Dismiss alert")
                    }
                    .controlSize(.small)
                    .lineLimit(1)
                    Text(keyHint)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(.regularMaterial)
            .nudgelyButtons()
        }
        .onExitCommand(perform: onDismiss)
    }

    private func subtitle(at now: Date) -> String {
        var parts = [timeText]
        if let serviceName { parts.append(serviceName) }
        parts.append(status(at: now))
        return parts.joined(separator: " · ")
    }

    private func status(at now: Date) -> String {
        let seconds = Int(event.start.timeIntervalSince(now))
        if seconds <= 0 { return "starting now" }
        if seconds < 60 { return "starts in \(seconds)s" }
        return "starts in \(CountdownFormatter.upcoming(from: now, to: event.start))"
    }

    /// How much of the wait since the alert appeared has passed, from 0 to 1.
    private func progress(at now: Date) -> Double {
        let total = event.start.timeIntervalSince(shownAt)
        guard total > 0 else { return 1 }
        return min(1, max(0, now.timeIntervalSince(shownAt) / total))
    }
}

/// A small ring that fills up as the meeting gets closer.
private struct CountdownRing: View {
    var progress: Double

    var body: some View {
        ZStack {
            Circle().stroke(.quaternary, lineWidth: 3)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(progress >= 1 ? Color.orange : Color.accentColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: 18, height: 18)
        .accessibilityHidden(true)
    }
}
