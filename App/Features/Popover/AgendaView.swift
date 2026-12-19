import NudgelyCore
import SwiftUI

struct AgendaView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focusedID: String?
    @State private var anytimeOpen = true

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(model.agenda.days) { day in
                        section(day)
                            .id(day.id)
                    }
                }
                .padding(.vertical, 4)
            }
            // Legacy scroll bars reserve a strip on the right and the cards stop short of the
            // header. Trackpad, wheel and keyboard scrolling still work.
            .scrollIndicators(.never)
            .accessibilityLabel("Agenda")
            .onChange(of: model.selectedDay) { _, day in
                scroll(proxy, to: AgendaBuilder.dayID(day, calendar: model.calendar), anchor: .top)
            }
            .onChange(of: focusedID) { _, id in
                guard let id else { return }
                scroll(proxy, to: id, anchor: .center)
            }
        }
    }

    @ViewBuilder
    private func section(_ day: AgendaDay) -> some View {
        if day.heading == .anytime {
            DisclosureGroup(isExpanded: $anytimeOpen) {
                rows(day)
            } label: {
                Text(day.title).font(.subheadline.weight(.semibold))
            }
            .accessibilityLabel("Anytime reminders")
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text(day.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(day.heading == .today ? Color.primary : Color.secondary)
                if day.entries.isEmpty {
                    Text("Nothing scheduled")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    rows(day)
                }
            }
        }
    }

    private func rows(_ day: AgendaDay) -> some View {
        let nowIndex = day.heading == .today ? nowLineIndex(day.entries) : nil
        return VStack(spacing: 8) {
            ForEach(Array(day.entries.enumerated()), id: \.element.id) { index, entry in
                if index == nowIndex {
                    NowLine(time: model.clockString(model.now))
                }
                if day.heading == .today, let gap = gap(before: entry) {
                    GapRow(gap: gap)
                }
                switch entry {
                case .event(let event):
                    EventRow(
                        event: event,
                        entryID: entry.id,
                        isFocused: focusedID == entry.id,
                        focus: $focusedID,
                        onArrow: move
                    )
                case .reminder(let reminder, let overdue):
                    ReminderRow(
                        reminder: reminder,
                        overdue: overdue,
                        entryID: entry.id,
                        isFocused: focusedID == entry.id,
                        focus: $focusedID,
                        onArrow: move
                    )
                }
            }
            if nowIndex == day.entries.count {
                NowLine(time: model.clockString(model.now))
            }
        }
    }

    /// A free stretch of 15+ minutes that ends where this event starts.
    private func gap(before entry: AgendaEntry) -> TimeSlot? {
        guard case .event(let event) = entry, !event.isAllDay else { return nil }
        return model.todayGaps.first { $0.end == event.start }
    }

    /// Where "now" falls among today's timed entries: before the first one still ahead.
    /// Nil when nothing timed has happened yet, so the line doesn't sit at the very top.
    private func nowLineIndex(_ entries: [AgendaEntry]) -> Int? {
        func time(_ entry: AgendaEntry) -> Date? {
            switch entry {
            case .event(let event): return event.isAllDay ? nil : event.start
            case .reminder(let reminder, _): return reminder.hasDueTime ? reminder.due : nil
            }
        }
        let timed = entries.enumerated().compactMap { index, entry in time(entry).map { (index, $0) } }
        guard let firstTimed = timed.first, firstTimed.1 <= model.now else { return nil }
        return timed.first { $0.1 > model.now }?.0 ?? entries.count
    }

    private func move(_ step: Int) {
        let ids = model.agenda.days.flatMap { $0.entries.map(\.id) }
        focusedID = AgendaNavigation.entry(after: focusedID, in: ids, step: step)
    }

    private func scroll(_ proxy: ScrollViewProxy, to id: String, anchor: UnitPoint) {
        if reduceMotion {
            proxy.scrollTo(id, anchor: anchor)
        } else {
            withAnimation(.easeInOut(duration: 0.15)) {
                proxy.scrollTo(id, anchor: anchor)
            }
        }
    }
}

/// A thin marker between past and upcoming entries in today's list.
private struct NowLine: View {
    var time: String

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(.red).frame(width: 6, height: 6)
            Rectangle().fill(.red.opacity(0.7)).frame(height: 1)
            Text(time)
                .font(.caption2.monospacedDigit().weight(.semibold))
                .foregroundStyle(.red)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Now, \(time)")
    }
}

/// "38 min free" between today's meetings, with a one-click focus session that fits the gap.
private struct GapRow: View {
    @Environment(AppModel.self) private var model
    var gap: TimeSlot

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "leaf")
                .imageScale(.small)
                .foregroundStyle(.green)
                .accessibilityHidden(true)
            Text("\(DurationText.hoursMinutes(gap.end.timeIntervalSince(max(gap.start, model.now)))) free")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            if model.focus == nil {
                Button {
                    model.statusMessage = model.startFocus(.until(gap.end))
                } label: {
                    Label("Focus", systemImage: "timer")
                }
                .buttonStyle(.plain)
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.accentColor)
                .help("Focus until \(model.settings.focusBufferMinutes) min before the next meeting")
                .axName("Start focus in this gap")
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
    }
}
