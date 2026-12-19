import AppKit
import NudgelyCore
import SwiftUI

struct PopoverView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if model.eventAccess != .fullAccess {
                OnboardingView()
            } else if model.calendars.isEmpty {
                EmptyCalendarsView()
            } else if model.allCalendarsHidden {
                FilteredEmptyView()
            } else if model.showingAvailability {
                AvailabilityPanel()
            } else if let draft = model.blockDraft {
                BlockTimeSheet(draft: draft)
            } else if let event = model.editing {
                EditEventView(
                    event: event,
                    onCancel: { model.editing = nil },
                    onSaved: { updated in
                        model.editing = nil
                        model.detail = updated
                    }
                )
            } else if let event = model.detail {
                EventDetailView(event: event)
            } else {
                PopoverHome()
            }
        }
        .frame(width: PopoverMetrics.width, height: PopoverMetrics.height)
        .background(.regularMaterial)
        .background(PopoverSizeLock())
        .nudgelyButtons()
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: model.showingAvailability)
        .task { await model.reload() }
    }
}

struct PopoverHome: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.settings.calmMode {
            CalmHome()
        } else {
            fullDay
        }
    }

    private var fullDay: some View {
        VStack(alignment: .leading, spacing: 8) {
            HeaderView()
            DayHealthLine()
            NextUpCard()
            MonthGridView()
            AgendaView()
            if let message = model.statusMessage {
                Text(message).font(.caption).foregroundStyle(.secondary)
            }
            UndoToast()
            FooterView()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}

struct MenuBarLabel: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 4) {
            Image(nsImage: icon)
            if let text {
                Text(text).font(.system(size: 13).monospacedDigit())
            }
        }
        .accessibilityLabel(accessibility)
    }

    private var icon: NSImage {
        // A running focus session or break always shows the disc: it's the visual timer.
        if let focus = model.focus, focus.isRunning {
            return MenuBarIcon.disc(fraction: focus.fractionLeft(at: model.now))
        }
        if model.settings.menuBarIconStyle == .timeDisc {
            return MenuBarIcon.disc(fraction: minutesUntilNext.map { min(1, $0 / 60) } ?? 0)
        }
        return MenuBarIcon.image(day: model.calendar.component(.day, from: model.now), urgent: urgent)
    }

    private var text: String? {
        if let focus = model.focus {
            if !focus.isRunning { return focus.kind == .rest ? "Break's over" : "Time's up" }
            let left = CountdownFormatter.compactMinutes(focus.remaining(at: model.now))
            return focus.kind == .rest ? "Break \(left)" : "Focus \(left)"
        }
        // The 15-minute heads-up: even in icon-only mode, the next meeting appears.
        if model.settings.headsUpEnabled, model.menuBar.text == nil || model.settings.menuBarStyle == .icon,
           let next = model.nextUp, let minutes = minutesUntilNext, minutes > 0, minutes <= 15 {
            return "\(MenuBarContentMaker.truncate(next.title, limit: model.settings.titleLimit)) in \(Int(minutes.rounded(.up)))m"
        }
        return model.menuBar.text
    }

    private var accessibility: String {
        if let focus = model.focus, focus.isRunning {
            return "\(focus.kind == .rest ? "Break" : "Focus"), \(Int((focus.remaining(at: model.now) / 60).rounded(.up))) minutes left"
        }
        return model.menuBar.accessibilityLabel
    }

    /// Minutes until the next meeting starts, or nil when none is coming today.
    private var minutesUntilNext: Double? {
        guard let next = model.nextUp, next.start > model.now else { return nil }
        return next.start.timeIntervalSince(model.now) / 60
    }

    /// A meeting starts within five minutes, or is running.
    private var urgent: Bool {
        guard let next = model.nextUp else { return false }
        return next.start.timeIntervalSince(model.now) <= 5 * 60
    }
}

#Preview("Week") {
    PopoverView()
        .environment(AppModel(service: MockCalendarService(), registerShortcuts: false))
}

#Preview("500 events") {
    PopoverView()
        .environment(AppModel(service: MockCalendarService(stressCount: 500), registerShortcuts: false))
}

enum PopoverMetrics {
    static let width: CGFloat = 360
    static var height: CGFloat {
        let available = (NSScreen.main?.visibleFrame.height ?? 800) - 16
        return min(600, max(480, available))
    }
}

private struct PopoverSizeLock: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        DispatchQueue.main.async { Self.apply(to: view) }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { Self.apply(to: nsView) }
    }

    private static func apply(to view: NSView) {
        guard let window = view.window else { return }
        let size = NSSize(width: PopoverMetrics.width, height: PopoverMetrics.height)
        let content = window.contentRect(forFrameRect: window.frame).size
        guard abs(content.width - size.width) > 1 || abs(content.height - size.height) > 1 else { return }
        window.setContentSize(size)
    }
}
