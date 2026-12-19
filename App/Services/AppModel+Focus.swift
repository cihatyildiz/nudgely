import AppKit
import NudgelyCore

/// A focus session or a break. Saved so it survives a relaunch.
struct FocusSession: Codable, Equatable {
    enum Kind: String, Codable {
        case focus
        case rest
    }

    var kind: Kind
    var start: Date
    var end: Date
    /// What the session is for, e.g. a reminder's title.
    var title: String?
    /// The meeting that cut the session short.
    var limitedBy: String?
    /// Set when time ran out and the user hasn't chosen what's next yet.
    var finishedAt: Date?
    /// The "Focus" calendar event, when sessions are written to the calendar.
    var eventID: String?
    var eventCalendarID: String?

    var isRunning: Bool { finishedAt == nil }
    var total: TimeInterval { max(1, end.timeIntervalSince(start)) }

    func remaining(at now: Date) -> TimeInterval { max(0, end.timeIntervalSince(now)) }

    /// How much of the session is left, from 1 (just started) to 0 (time's up).
    func fractionLeft(at now: Date) -> Double { remaining(at: now) / total }
}

extension AppModel {
    private static let focusKey = "nudgely.focusSession"

    func planFocus(_ request: FocusRequest) -> FocusPlanResult {
        FocusPlanner.plan(
            request,
            now: clock(),
            events: shownEvents,
            defaultMinutes: settings.focusMinutes,
            buffer: TimeInterval(settings.focusBufferMinutes * 60),
            calendar: calendar
        )
    }

    /// Starts a focus session and returns a short message for the command bar or card.
    @discardableResult
    func startFocus(_ request: FocusRequest, title: String? = nil) -> String {
        let result = planFocus(request)
        guard case .plan(let plan) = result else { return focusMessage(result) }
        if let current = focus { closeFocusEvent(current, at: plan.start) }
        var session = FocusSession(kind: .focus, start: plan.start, end: plan.end, title: title, limitedBy: plan.limitedBy)
        if settings.focusWritesToCalendar {
            let calendarID = settings.focusCalendarID ?? settings.defaultCalendarID
            if let id = try? service.createEvent(NewEventDraft(
                title: title.map { "Focus: \($0)" } ?? "Focus",
                start: plan.start,
                end: plan.end,
                isAllDay: false,
                calendarID: calendarID,
                location: nil,
                notes: "Started from Nudgely",
                recurrence: nil
            )) {
                session.eventID = id
                session.eventCalendarID = calendarID ?? service.defaultEventCalendarID()
                Task { await reload() }
            }
        }
        focus = session
        persistFocus()
        armFocusTimer()
        runShortcut(settings.focusOnShortcut)
        refreshDerived()
        return focusMessage(result)
    }

    /// "Keep going": adds time, still stopping before the next meeting.
    /// Returns a message when there's no room left before it.
    @discardableResult
    func extendFocus(minutes: Int) -> String? {
        guard var session = focus else { return nil }
        let now = clock()
        let from = max(now, session.end)
        let wanted = from.addingTimeInterval(TimeInterval(minutes * 60))
        let result = planFocus(.until(wanted))
        guard case .plan(let plan) = result, plan.end > now else { return focusMessage(result) }
        session.limitedBy = plan.limitedBy
        session.end = plan.end
        session.finishedAt = nil
        updateFocusEvent(session)
        focus = session
        persistFocus()
        armFocusTimer()
        alerts.closeFocusPanel()
        refreshDerived()
        return nil
    }

    func stopFocus() {
        guard let session = focus else { return }
        closeFocusEvent(session, at: clock())
        focus = nil
        focusTask?.cancel()
        persistFocus()
        alerts.closeFocusPanel()
        if session.kind == .focus { runShortcut(settings.focusOffShortcut) }
        refreshDerived()
    }

    /// A short break after a session. Breaks are never written to the calendar.
    func startBreak(minutes: Int = 5) {
        if let session = focus { closeFocusEvent(session, at: clock()) }
        runShortcut(settings.focusOffShortcut)
        let now = clock()
        focus = FocusSession(kind: .rest, start: now, end: now.addingTimeInterval(TimeInterval(minutes * 60)))
        persistFocus()
        armFocusTimer()
        alerts.closeFocusPanel()
        refreshDerived()
    }

    /// Time's up: ask what's next instead of forcing a break.
    func focusTimeUp() {
        guard var session = focus, session.isRunning else { return }
        session.finishedAt = clock()
        focus = session
        persistFocus()
        if settings.nudgeSound { NSSound(named: "Glass")?.play() }
        alerts.showFocusEnded(session)
        refreshDerived()
    }

    func restoreFocus() {
        guard let data = storage.data(forKey: Self.focusKey),
              let session = try? JSONDecoder().decode(FocusSession.self, from: data) else { return }
        // A session that ended long ago (Mac asleep, app quit) is just cleared.
        if session.end.addingTimeInterval(30 * 60) < clock() {
            storage.removeObject(forKey: Self.focusKey)
            return
        }
        focus = session
        armFocusTimer()
    }

    func focusMessage(_ result: FocusPlanResult) -> String {
        switch result {
        case .plan(let plan):
            let until = clockString(plan.end)
            if let meeting = plan.limitedBy { return "Focusing until \(until), before \(meeting)" }
            return "Focusing until \(until)"
        case .noRoom(let title, let minutes):
            return title.isEmpty ? "Not enough time for a focus session" : "\(title) starts in \(minutes) min — not enough time to focus"
        case .notFound(let name):
            return "No upcoming meeting called “\(name)”"
        }
    }

    private func armFocusTimer() {
        focusTask?.cancel()
        guard let session = focus, session.isRunning else { return }
        let delay = max(0, session.end.timeIntervalSinceNow)
        focusTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.focusTimeUp()
        }
    }

    private func persistFocus() {
        if let focus, let data = try? JSONEncoder().encode(focus) {
            storage.set(data, forKey: Self.focusKey)
        } else {
            storage.removeObject(forKey: Self.focusKey)
        }
    }

    /// Moves the calendar event's end to match an extended session.
    private func updateFocusEvent(_ session: FocusSession) {
        guard let id = session.eventID, let calendarID = session.eventCalendarID else { return }
        if let newID = try? service.updateEvent(
            id: id,
            calendarID: calendarID,
            edit: EventEdit(
                title: session.title.map { "Focus: \($0)" } ?? "Focus",
                start: session.start,
                end: session.end,
                isAllDay: false,
                calendarID: calendarID,
                location: nil,
                notes: "Started from Nudgely"
            ),
            futureEvents: false
        ) {
            focus?.eventID = newID
        }
        Task { await reload() }
    }

    /// Ending early trims the calendar event to the time actually spent; under a minute removes it.
    private func closeFocusEvent(_ session: FocusSession, at time: Date) {
        guard session.kind == .focus, let id = session.eventID, let calendarID = session.eventCalendarID,
              time < session.end else { return }
        if time.timeIntervalSince(session.start) < 60 {
            try? service.deleteEvent(id: id, calendarID: calendarID)
        } else {
            var trimmed = session
            trimmed.end = time
            updateFocusEvent(trimmed)
        }
        Task { await reload() }
    }

    /// Runs a Shortcut the user named in Settings, e.g. one that turns macOS Focus on.
    /// Third-party apps can't switch Focus directly; Shortcuts can.
    private func runShortcut(_ name: String?) {
        guard let name = name?.trimmingCharacters(in: .whitespaces), !name.isEmpty,
              let encoded = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "shortcuts://run-shortcut?name=\(encoded)") else { return }
        NSWorkspace.shared.open(url)
    }
}
