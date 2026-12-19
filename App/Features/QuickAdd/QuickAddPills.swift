import NudgelyCore
import SwiftUI

/// What quick add understood, as colored pills: title, date, time, length, repeat, place, calendar.
struct QuickAddPills: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        pills
    }

    private var pills: some View {
        let parsed = QuickAddParser.parse(model.quickAddText, now: model.now, calendar: model.calendar, mode: model.quickAddMode)
        let parts = pillParts(parsed)
        return FlowLayout(spacing: 6) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                pill(part)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(parts.map(\.text).joined(separator: ", "))
    }

    private struct Pill {
        var text: String
        var symbol: String
        var color: Color
    }

    /// One pill per recognised part, each kind in its own color so the user can see what was understood.
    private func pillParts(_ parsed: ParsedQuickAdd) -> [Pill] {
        var parts = [Pill(text: parsed.title.isEmpty ? "Title" : parsed.title, symbol: "textformat", color: .secondary)]
        if let start = parsed.start {
            var style = Date.FormatStyle(date: .abbreviated, time: .omitted).weekday(.abbreviated)
            style.locale = model.calendar.locale ?? .current
            style.timeZone = model.calendar.timeZone
            parts.append(Pill(text: start.formatted(style), symbol: "calendar", color: .blue))
            if !parsed.isAllDay {
                parts.append(Pill(text: model.clockString(start), symbol: "clock", color: .blue))
            }
        }
        if let start = parsed.start, let end = parsed.end, !parsed.isAllDay, model.quickAddMode == .event {
            parts.append(Pill(text: DurationText.hoursMinutes(end.timeIntervalSince(start)), symbol: "hourglass", color: .teal))
        }
        if parsed.isAllDay { parts.append(Pill(text: "All day", symbol: "sun.max", color: .blue)) }
        if let recurrence = parsed.recurrence {
            parts.append(Pill(text: label(recurrence), symbol: "repeat", color: .purple))
        }
        if let location = parsed.location {
            parts.append(Pill(text: location, symbol: "mappin.and.ellipse", color: .green))
        }
        if let destination = model.quickAddDestination(hint: parsed.calendarHint) {
            parts.append(Pill(text: destination.title, symbol: "circle.fill", color: NudgelyColor.color(hex: destination.colorHex)))
        }
        return parts
    }

    private func pill(_ part: Pill) -> some View {
        Label {
            Text(part.text)
        } icon: {
            Image(systemName: part.symbol)
                .foregroundStyle(part.color)
        }
        .font(.caption)
        .lineLimit(1)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(part.color.opacity(0.12), in: Capsule())
    }

    private func label(_ recurrence: QuickAddRecurrence) -> String {
        switch recurrence {
        case .daily: return "Every day"
        case .weekdays: return "Weekdays"
        case .weekly: return "Weekly"
        case .monthly: return "Monthly"
        case .weeklyOn(let weekday):
            let names = Calendar.current.weekdaySymbols
            return "Every \(names.indices.contains(weekday - 1) ? names[weekday - 1] : "week")"
        }
    }
}

/// Lays children out left to right and wraps to a new line when the row is full.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = rows[rows.count - 1].indices.isEmpty ? size.width : rows[rows.count - 1].width + spacing + size.width
            if needed > width && !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            var row = rows[rows.count - 1]
            row.width = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
            rows[rows.count - 1] = row
        }
        return rows
    }
}
