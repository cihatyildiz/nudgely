import NudgelyCore
import SwiftUI

struct MonthGridView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorSchemeContrast) private var contrast
    @FocusState private var focused: Bool
    @AppStorage("nudgely.monthFolded") private var folded = true
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Button("Previous month", systemImage: "chevron.left") { model.shiftMonth(by: -1) }
                    .labelStyle(.iconOnly)
                    .axName("Previous month")
                Spacer()
                Button(model.month.title) { model.showToday() }
                    .buttonStyle(.plain)
                    .font(.subheadline.weight(.semibold))
                    .help("Go to today")
                    .axName("Show today")
                Button(folded ? "Show month" : "Show week", systemImage: folded ? "chevron.down" : "chevron.up") {
                    folded.toggle()
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help(folded ? "Show the whole month" : "Show one week")
                .axName(folded ? "Show month" : "Show week")
                Spacer()
                Button("Next month", systemImage: "chevron.right") { model.shiftMonth(by: 1) }
                    .labelStyle(.iconOnly)
                    .axName("Next month")
            }
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(Array(weekdayLetters.enumerated()), id: \.offset) { _, letter in
                    Text(letter)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                }
                ForEach(visibleDays) { day in
                    dayCell(day)
                }
            }
        }
        .focusable()
        .focused($focused)
        .onAppear { focused = true }
        .onKeyPress(.leftArrow) { move(-1); return .handled }
        .onKeyPress(.rightArrow) { move(1); return .handled }
        .onKeyPress(.upArrow) { move(-7); return .handled }
        .onKeyPress(.downArrow) { move(7); return .handled }
        .accessibilityLabel("Month, \(model.month.title)")
    }

    private func dayCell(_ day: MonthDayCell) -> some View {
        let selected = model.calendar.isDate(day.date, inSameDayAs: model.selectedDay)
        return Button {
            model.select(day: day.date)
        } label: {
            VStack(spacing: 2) {
                Text(day.date.formatted(.dateTime.day()))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(day.isInMonth ? Color.primary : Color.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(4)
                    .background(background(day: day, selected: selected), in: Circle())
                    .overlay {
                        if contrast == .increased && (selected || day.isToday) {
                            Circle().strokeBorder(Color.accentColor, lineWidth: selected ? 2 : 1)
                        }
                    }
                HStack(spacing: 2) {
                    ForEach(day.colors, id: \.self) { hex in
                        Circle().fill(NudgelyColor.color(hex: hex)).frame(width: 4, height: 4)
                    }
                }
                .frame(height: 4)
            }
        }
        .buttonStyle(.plain)
        .axName(day.date.formatted(date: .complete, time: .omitted))
        .accessibilityAddTraits(day.isToday ? .isSelected : [])
    }

    /// "S M T W T F S", starting on the user's first weekday.
    private var weekdayLetters: [String] {
        let calendar = model.calendar
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    /// The whole month, or just the week holding the selected day.
    private var visibleDays: [MonthDayCell] {
        let days = model.month.days
        guard folded, days.count % 7 == 0 else { return days }
        let index = days.firstIndex { model.calendar.isDate($0.date, inSameDayAs: model.selectedDay) }
            ?? days.firstIndex { $0.isToday }
            ?? 0
        let weekStart = (index / 7) * 7
        return Array(days[weekStart..<(weekStart + 7)])
    }

    private func background(day: MonthDayCell, selected: Bool) -> Color {
        if selected { return Color.accentColor.opacity(contrast == .increased ? 0.5 : 0.25) }
        if day.isToday { return Color.accentColor.opacity(contrast == .increased ? 0.28 : 0.12) }
        return .clear
    }

    private func move(_ days: Int) {
        let next = model.calendar.date(byAdding: .day, value: days, to: model.selectedDay) ?? model.selectedDay
        model.select(day: next)
    }
}
