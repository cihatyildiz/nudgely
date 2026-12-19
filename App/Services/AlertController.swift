import AppKit
import Foundation
import NudgelyCore
import SwiftUI

@MainActor
final class AlertController {
    weak var model: AppModel?
    private let defaults: UserDefaults
    private var tasks: [String: Task<Void, Never>] = [:]
    /// Alerts already shown, kept until each meeting is over so midnight or a wake can't repeat one.
    private var handled = HandledAlertLog()
    private var loadedHandled = false
    private var snoozes: [String: Date] = [:]
    /// Panels on screen, oldest first, stacked down the screen edge: meeting alerts (keyed by
    /// event id), nudges ("nudge:…") and the focus panel ("focus").
    private var panels: [(eventID: String, panel: AuxPanel)] = []
    private var autoClose: [String: Task<Void, Never>] = [:]
    private static let focusPanelID = "focus"
    private static let nudgeSize = NSSize(width: 360, height: 92)
    private static let focusPanelSize = NSSize(width: 360, height: 128)
    private var notice: AuxPanel?
    private var noticeTask: Task<Void, Never>?

    private static let alertSize = NSSize(width: 380, height: 128)
    private static let noticeSize = NSSize(width: 280, height: 72)
    private static let gap: CGFloat = 8

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Rebuilds every timer from the current events and settings, so a changed lead time,
    /// a moved meeting, or time spent asleep never leaves a timer pointing at an old fire date.
    func reschedule() {
        guard let model else { return }
        loadHandled()
        if handled.prune(now: model.now) { persist() }
        let settings = AlertScheduleSettings(
            enabled: model.settings.alertsEnabled,
            lead: TimeInterval(model.settings.leadMinutes * 60),
            linksOnly: model.settings.linksOnly,
            excludedCalendarIDs: model.settings.excludedAlertCalendarIDs.union(model.settings.hiddenCalendarIDs)
        )
        let alerts = AlertScheduler.schedule(
            events: model.shownEvents,
            now: model.now,
            settings: settings,
            alreadyHandled: handled.ids,
            snoozes: snoozes.map { SnoozeRequest(eventID: $0.key, until: $0.value) },
            extraDomains: model.settings.extraMeetingDomains
        )
        tasks.values.forEach { $0.cancel() }
        tasks = [:]
        let visible = Set(panels.map(\.eventID))
        let nudges = NudgeScheduler.schedule(
            events: model.shownEvents,
            now: model.now,
            settings: NudgeSettings(
                wrapUp: model.settings.wrapUpEnabled,
                excludedCalendarIDs: model.settings.excludedAlertCalendarIDs.union(model.settings.hiddenCalendarIDs),
                travelMinutes: model.settings.travelMinutes
            ),
            handled: handled.ids
        )
        for nudge in nudges where !visible.contains("nudge:" + nudge.key) {
            let fireDate = nudge.fireDate
            tasks["nudge:" + nudge.key] = Task { [weak self] in
                let delay = max(0, fireDate.timeIntervalSinceNow)
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                guard !Task.isCancelled else { return }
                self?.fireNudge(nudge)
            }
        }
        for alert in alerts where !visible.contains(alert.eventID) {
            let eventID = alert.eventID
            let fireDate = alert.fireDate
            tasks[eventID] = Task { [weak self] in
                let delay = max(0, fireDate.timeIntervalSinceNow)
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                guard !Task.isCancelled else { return }
                self?.fire(eventID)
            }
        }
    }

    func showNoMeeting() {
        closeNotice()
        let size = Self.noticeSize
        let panel = AuxPanel.make(size: size)
        panel.host(width: size.width, height: size.height) {
            Text("No meeting soon")
                .font(.headline)
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.regularMaterial)
        }
        notice = panel
        layout()
        panel.orderFrontRegardless()
        noticeTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard !Task.isCancelled else { return }
            self?.closeNotice()
        }
    }

    private func fire(_ eventID: String) {
        tasks[eventID] = nil
        guard let model, let event = model.shownEvents.first(where: { $0.id == eventID }) else { return }
        guard !handled.contains(eventID), !panels.contains(where: { $0.eventID == eventID }) else { return }
        handled.record(eventID, eventEnd: event.end)
        snoozes[eventID] = nil
        persist()
        if model.settings.soundEnabled {
            NSSound(named: "Glass")?.play()
        }
        // The meeting is here, so its wrap-up nudge has done its job.
        close("nudge:wrapUp:" + eventID)
        if model.settings.fullScreenAlert {
            showFullScreen(event)
            return
        }
        let size = Self.alertSize
        let panel = AuxPanel.make(size: size)
        panel.host(width: size.width, height: size.height) {
            MeetingAlertView(
                event: event,
                timeText: "\(model.clockString(event.start))–\(model.clockString(event.end))",
                serviceName: model.links(for: event).primary.map { EventGlyph.serviceName($0.service) },
                canJoin: model.links(for: event).primary != nil,
                onJoin: { [weak self] in
                    self?.model?.join(event)
                    self?.close(eventID)
                },
                onSnooze: { [weak self] minutes in
                    self?.snooze(eventID, minutes: minutes)
                },
                onDismiss: { [weak self] in
                    self?.close(eventID)
                }
            )
        }
        panels.append((eventID, panel))
        layout()
        // Shown without taking the keyboard, so typing elsewhere isn't interrupted.
        // Clicking the panel makes it key, and then Esc dismisses it.
        panel.orderFrontRegardless()
    }

    private func fireNudge(_ nudge: ScheduledNudge) {
        let id = "nudge:" + nudge.key
        tasks[id] = nil
        guard let model, let event = model.shownEvents.first(where: { $0.id == nudge.eventID }) else { return }
        guard !handled.contains(nudge.key), !panels.contains(where: { $0.eventID == id }) else { return }
        handled.record(nudge.key, eventEnd: event.end)
        persist()
        if model.settings.nudgeSound { NSSound(named: "Tink")?.play() }
        let minutes = max(1, Int((event.start.timeIntervalSince(model.clock()) / 60).rounded()))
        let focusing = model.focus?.kind == .focus && model.focus?.isRunning == true
        let hint: String
        switch nudge.kind {
        case .wrapUp:
            hint = focusing ? "Write one line about where you stopped, so it's easy to pick up again." : "Save your work and get ready."
        case .leaveSoon:
            hint = event.location.map { "Heading to \($0)." } ?? "Get your things together."
        case .leaveNow:
            hint = "Starts at \(model.clockString(event.start))."
        }
        show(id: id, size: Self.nudgeSize, autoCloseAfter: 90) {
            NudgeView(
                symbol: nudge.kind == .wrapUp ? "hourglass" : "figure.walk",
                message: NudgeScheduler.message(for: nudge.kind, title: event.title, minutes: minutes),
                hint: hint,
                onDismiss: { [weak self] in self?.close(id) }
            )
        }
    }

    func showFocusEnded(_ session: FocusSession) {
        close(Self.focusPanelID)
        show(id: Self.focusPanelID, size: Self.focusPanelSize, autoCloseAfter: nil) {
            FocusEndView(
                isBreak: session.kind == .rest,
                title: session.title,
                onKeepGoing: { [weak self] in
                    if let message = self?.model?.extendFocus(minutes: 10) {
                        self?.model?.statusMessage = message
                        self?.model?.stopFocus()
                    }
                },
                onBreak: { [weak self] in self?.model?.startBreak(minutes: 5) },
                onFocusAgain: { [weak self] in
                    self?.model?.stopFocus()
                    self?.model?.startFocus(.standard)
                },
                onStop: { [weak self] in self?.model?.stopFocus() }
            )
        }
    }

    func closeFocusPanel() {
        close(Self.focusPanelID)
    }

    enum Sample { case meeting, nudge, focusEnd, fullScreen }

    /// Shows a made-up alert from Settings, so people can see each one without waiting for a meeting.
    /// Samples never touch the calendar, the handled log or a real focus session.
    func showSample(_ sample: Sample) {
        let start = (model?.clock() ?? Date()).addingTimeInterval(60)
        let event = CalendarEvent(
            id: "sample-\(UUID().uuidString)",
            eventIdentifier: "sample",
            title: "Sample: Team standup",
            start: start,
            end: start.addingTimeInterval(15 * 60),
            isAllDay: false,
            calendarID: "sample",
            calendarColorHex: "7C5CBF",
            location: nil,
            notes: nil,
            url: URL(string: "https://zoom.us/j/123456789"),
            myStatus: .accepted,
            hasAttendees: true
        )
        let id = "sample:\(sample)"
        close(id)
        let time = model.map { "\($0.clockString(event.start))–\($0.clockString(event.end))" } ?? ""
        switch sample {
        case .meeting:
            show(id: id, size: Self.alertSize, autoCloseAfter: 20) {
                MeetingAlertView(event: event, timeText: time, serviceName: "Zoom", canJoin: true,
                                 onJoin: { [weak self] in self?.close(id) },
                                 onSnooze: { [weak self] _ in self?.close(id) },
                                 onDismiss: { [weak self] in self?.close(id) })
            }
        case .nudge:
            show(id: id, size: Self.nudgeSize, autoCloseAfter: 20) {
                NudgeView(symbol: "hourglass", message: "Wrap up · Team standup in 5 min",
                          hint: "Write one line about where you stopped, so it's easy to pick up again.",
                          onDismiss: { [weak self] in self?.close(id) })
            }
        case .focusEnd:
            show(id: id, size: Self.focusPanelSize, autoCloseAfter: 20) {
                FocusEndView(isBreak: false, title: "Sample task",
                             onKeepGoing: { [weak self] in self?.close(id) },
                             onBreak: { [weak self] in self?.close(id) },
                             onFocusAgain: { [weak self] in self?.close(id) },
                             onStop: { [weak self] in self?.close(id) })
            }
        case .fullScreen:
            let mouse = NSEvent.mouseLocation
            guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
            let panel = AuxPanel.makeFullScreen(on: screen)
            panel.host(width: screen.frame.width, height: screen.frame.height) {
                FullScreenAlertView(event: event, timeText: time, canJoin: true,
                                    onJoin: { [weak self] in self?.close(id) },
                                    onSnooze: { [weak self] _ in self?.close(id) },
                                    onDismiss: { [weak self] in self?.close(id) })
            }
            panels.append((id, panel))
            panel.setFrame(screen.frame, display: true)
            panel.makeKeyAndOrderFront(nil)
            autoClose[id] = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 8_000_000_000)
                guard !Task.isCancelled else { return }
                self?.close(id)
            }
        }
    }

    /// Adds a small panel to the stack in the top-right corner, without taking the keyboard.
    private func show<Content: View>(id: String, size: NSSize, autoCloseAfter seconds: TimeInterval?, @ViewBuilder content: () -> Content) {
        let panel = AuxPanel.make(size: size)
        panel.host(width: size.width, height: size.height, content: content)
        panels.append((id, panel))
        layout()
        panel.orderFrontRegardless()
        if let seconds {
            autoClose[id] = Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                guard !Task.isCancelled else { return }
                self?.close(id)
            }
        }
    }

    /// The opt-in alert that covers the screen at meeting time, for people who miss small pop-ups.
    /// It takes the keyboard on purpose so Return joins and Esc dismisses.
    private func showFullScreen(_ event: CalendarEvent) {
        guard let model else { return }
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
        let eventID = event.id
        let panel = AuxPanel.makeFullScreen(on: screen)
        panel.host(width: screen.frame.width, height: screen.frame.height) {
            FullScreenAlertView(
                event: event,
                timeText: "\(model.clockString(event.start))–\(model.clockString(event.end))",
                canJoin: model.links(for: event).primary != nil,
                onJoin: { [weak self] in
                    self?.model?.join(event)
                    self?.close(eventID)
                },
                onSnooze: { [weak self] minutes in self?.snooze(eventID, minutes: minutes) },
                onDismiss: { [weak self] in self?.close(eventID) }
            )
        }
        panels.append((eventID, panel))
        panel.setFrame(screen.frame, display: true)
        panel.makeKeyAndOrderFront(nil)
    }

    private func snooze(_ eventID: String, minutes: Int) {
        handled.forget(eventID)
        snoozes[eventID] = (model?.clock() ?? Date()).addingTimeInterval(TimeInterval(minutes * 60))
        persist()
        close(eventID)
        reschedule()
    }

    private func close(_ eventID: String) {
        autoClose[eventID]?.cancel()
        autoClose[eventID] = nil
        guard let index = panels.firstIndex(where: { $0.eventID == eventID }) else { return }
        let panel = panels.remove(at: index).panel
        panel.close()
        layout()
    }

    private func closeNotice() {
        noticeTask?.cancel()
        noticeTask = nil
        notice?.close()
        notice = nil
    }

    /// Stacks the alert panels from the top-right corner down, with the notice under them.
    private func layout() {
        var offset: CGFloat = 0
        for entry in panels where !entry.panel.coversScreen {
            entry.panel.placeTopRightOfMouse(down: offset)
            offset += entry.panel.frame.height + Self.gap
        }
        notice?.placeTopRightOfMouse(down: offset)
    }

    private func loadHandled() {
        guard !loadedHandled else { return }
        loadedHandled = true
        // The old day-keyed log can't say when each meeting ends, so it's dropped.
        defaults.removeObject(forKey: Self.legacyKey)
        if let data = defaults.data(forKey: Self.key),
           let stored = try? JSONDecoder().decode(HandledAlertLog.self, from: data) {
            handled = stored
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(handled) {
            defaults.set(data, forKey: Self.key)
        }
    }

    private static let key = "nudgely.handledAlerts.v2"
    private static let legacyKey = "nudgely.handledAlerts"
}
