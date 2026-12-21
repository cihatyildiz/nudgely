import NudgelyCore
import SwiftUI

/// A quiet heads-up in the corner: "Wrap up · Standup in 5 min", with one line of advice.
struct NudgeView: View {
    var symbol: String
    var message: String
    var hint: String
    var onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(Color.accentColor)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(message)
                    .font(.headline)
                    .lineLimit(1)
                Text(hint)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            Button("OK", action: onDismiss)
                .controlSize(.small)
                .keyboardShortcut(.cancelAction)
                .axName("Dismiss nudge")
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.regularMaterial)
        .nudgelyButtons()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(message). \(hint)")
    }
}

/// "Time's up": keep going, take a break, or stop. Nothing is forced.
struct FocusEndView: View {
    var isBreak: Bool
    var title: String?
    var onKeepGoing: () -> Void
    var onBreak: () -> Void
    var onFocusAgain: () -> Void
    var onStop: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: isBreak ? "cup.and.saucer.fill" : "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(isBreak ? Color.teal : Color.green)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(isBreak ? "Break's over" : "Focus time's up")
                        .font(.headline)
                    Text(isBreak ? "Ready for another round?" : (title.map { "Nice work on “\($0)”." } ?? "Nice work. What's next?"))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            HStack(spacing: 6) {
                if isBreak {
                    Button("Focus again", action: onFocusAgain)
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                        .axName("Start another focus session")
                    Spacer(minLength: 0)
                    Button("Done", action: onStop)
                        .keyboardShortcut(.cancelAction)
                        .axName("Done for now")
                } else {
                    Button("Keep going +10", action: onKeepGoing)
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                        .axName("Keep going for 10 more minutes")
                    Button("5 min break", action: onBreak)
                        .axName("Take a 5 minute break")
                    Spacer(minLength: 0)
                    Button("Stop", action: onStop)
                        .keyboardShortcut(.cancelAction)
                        .axName("Stop focusing")
                }
            }
            .controlSize(.small)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.regularMaterial)
        .nudgelyButtons()
    }
}

/// The opt-in full-screen meeting alert. Big, clear, and easy to leave: Return joins, Esc dismisses.
struct FullScreenAlertView: View {
    var event: CalendarEvent
    var timeText: String
    var canJoin: Bool
    var onJoin: () -> Void
    var onSnooze: (Int) -> Void
    var onDismiss: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(spacing: 20) {
                Image(systemName: canJoin ? "video.circle.fill" : "bell.circle.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(.white.opacity(0.9))
                    .accessibilityHidden(true)
                Text(event.title)
                    .font(.system(size: 44, weight: .bold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                Text("\(timeText) · \(status(at: context.date))")
                    .font(.title2.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.8))
                HStack(spacing: 12) {
                    if canJoin {
                        Button("Join", action: onJoin)
                            .buttonStyle(.borderedProminent)
                            .keyboardShortcut(.defaultAction)
                            .axName("Join \(event.title)")
                    }
                    Button("Snooze 1 min") { onSnooze(1) }
                        .axName("Snooze alert for 1 minute")
                        .keyboardShortcut("1", modifiers: [])
                    Button("Snooze 5 min") { onSnooze(5) }
                        .axName("Snooze alert for 5 minutes")
                        .keyboardShortcut("5", modifiers: [])
                    Button("Dismiss", action: onDismiss)
                        .axName("Dismiss full-screen alert")
                        .keyboardShortcut(.cancelAction)
                }
                .controlSize(.large)
                Text(canJoin ? "↩ Join · 1 or 5 to snooze · Esc to dismiss" : "1 or 5 to snooze · Esc to dismiss")
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.6))
            }
            .foregroundStyle(.white)
            .padding(40)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                ZStack {
                    Color.black.opacity(0.8)
                    // A tint of the calendar's color, so it's clear which calendar it's from.
                    NudgelyColor.color(hex: event.calendarColorHex).opacity(0.25)
                }
            }
        }
        .onExitCommand(perform: onDismiss)
    }

    private func status(at now: Date) -> String {
        let seconds = Int(event.start.timeIntervalSince(now))
        if seconds <= 0 { return "starting now" }
        if seconds < 60 { return "starts in \(seconds)s" }
        return "starts in \(CountdownFormatter.upcoming(from: now, to: event.start))"
    }
}
