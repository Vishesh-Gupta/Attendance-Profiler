import SwiftUI
import AttendanceCore

/// A calendar month, laid out as full weeks starting on Sunday (the same as the Android app).
struct EventMonth: Hashable {
    var year: Int
    var month: Int

    static func containing(_ epochDay: Int) -> EventMonth {
        let parts = Calendar.current.dateComponents([.year, .month], from: EpochDay.date(epochDay))
        return EventMonth(year: parts.year ?? 1970, month: parts.month ?? 1)
    }

    func adding(_ months: Int) -> EventMonth {
        let index = year * 12 + (month - 1) + months
        return EventMonth(year: index / 12, month: index % 12 + 1)
    }

    private var firstDate: Date {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: 1)) ?? Date()
    }

    var title: String { firstDate.formatted(.dateTime.month(.wide).year()) }

    /// Epoch days in rows of seven, including the days borrowed from neighbouring months.
    var weeks: [[Int]] {
        let calendar = Calendar.current
        let first = EpochDay.from(firstDate)
        let length = calendar.range(of: .day, in: .month, for: firstDate)?.count ?? 30
        let last = first + length - 1
        let leading = calendar.component(.weekday, from: firstDate) - 1
        let trailing = 7 - calendar.component(.weekday, from: EpochDay.date(last))
        let days = Array((first - leading)...(last + trailing))
        return stride(from: 0, to: days.count, by: 7).map { start -> [Int] in
            Array(days[start..<min(start + 7, days.count)])
        }
    }
}

/// Month grid with a dot under each day that has events. Tapping a day selects it.
struct EventCalendar: View {
    let events: [Event]
    @Binding var month: EventMonth
    @Binding var selectedDay: Int

    var body: some View {
        let today = EpochDay.today()
        VStack(spacing: 4) {
            header(today: today)
            HStack(spacing: 0) {
                ForEach(Array(Calendar.current.veryShortStandaloneWeekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(Palette.onSurfaceVariant)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
            ForEach(month.weeks, id: \.self) { week in
                HStack(spacing: 0) {
                    ForEach(week, id: \.self) { day in
                        CalendarDayCell(
                            day: day,
                            inMonth: EventMonth.containing(day) == month,
                            eventCount: events.filter { $0.isOn(day) }.count,
                            isToday: day == today,
                            isSelected: day == selectedDay
                        ) {
                            selectedDay = day
                            month = EventMonth.containing(day)
                        }
                    }
                }
            }
        }
    }

    private func header(today: Int) -> some View {
        HStack(spacing: 4) {
            Button { month = month.adding(-1) } label: {
                Image(systemName: "chevron.left").frame(width: 36, height: 32)
            }
            .accessibilityLabel("Previous month")
            Text(month.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.onSurface)
                .frame(maxWidth: .infinity)
            if EventMonth.containing(today) != month || selectedDay != today {
                Button("Today") {
                    month = EventMonth.containing(today)
                    selectedDay = today
                }
                .font(.caption.weight(.semibold))
            }
            Button { month = month.adding(1) } label: {
                Image(systemName: "chevron.right").frame(width: 36, height: 32)
            }
            .accessibilityLabel("Next month")
        }
        .tint(Palette.primary)
    }
}

private struct CalendarDayCell: View {
    let day: Int
    let inMonth: Bool
    let eventCount: Int
    let isToday: Bool
    let isSelected: Bool
    let action: () -> Void

    private var label: String {
        let date = EpochDay.date(day).formatted(.dateTime.weekday(.wide).month(.wide).day())
        return eventCount > 0 ? "\(date), \(eventCount) event\(eventCount > 1 ? "s" : "")" : date
    }

    private var numberColor: Color {
        if isSelected { return Palette.onPrimary }
        return inMonth ? Palette.onSurface : Palette.outline
    }

    private var dotColor: Color {
        if eventCount == 0 { return Color.clear }
        return isSelected ? Palette.onPrimary : Palette.tertiary
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Text(EpochDay.date(day).formatted(.dateTime.day()))
                    .font(.footnote.weight(eventCount > 0 ? .bold : .regular))
                    .foregroundStyle(numberColor)
                Circle().fill(dotColor).frame(width: 5, height: 5)
            }
            .frame(width: 36, height: 36)
            .background(Circle().fill(isSelected ? Palette.primary : Color.clear))
            .overlay(Circle().stroke(isToday && !isSelected ? Palette.primary : Color.clear, lineWidth: 1))
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
