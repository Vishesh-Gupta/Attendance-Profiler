import Foundation

/// Whole days since 1970-01-01, counted in the given calendar's time zone. Matches Android's
/// `LocalDate.toEpochDay()`, which is what the backend stores for event dates.
public enum EpochDay {
    private static var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    public static func from(_ date: Date, calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let midnightUTC = utc.date(from: DateComponents(year: parts.year, month: parts.month, day: parts.day))!
        return Int((midnightUTC.timeIntervalSince1970 / 86_400).rounded())
    }

    public static func today(calendar: Calendar = .current) -> Int { from(Date(), calendar: calendar) }

    /// Midnight at the start of that day in the given calendar.
    public static func date(_ epochDay: Int, calendar: Calendar = .current) -> Date {
        let parts = utc.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: Double(epochDay) * 86_400))
        return calendar.date(from: DateComponents(year: parts.year, month: parts.month, day: parts.day))!
    }
}

public enum Format {
    public static func day(_ epochDay: Int) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: EpochDay.date(epochDay))
    }

    /// "Sep 11, 2026" for one-day events, "Sep 11, 2026 – Sep 13, 2026" for longer ones.
    public static func eventDates(_ event: Event) -> String {
        event.endEpochDay == event.startEpochDay ? day(event.startEpochDay) : "\(day(event.startEpochDay)) – \(day(event.endEpochDay))"
    }

    public static func percent(_ rate: Double) -> String { "\(Int((rate * 100).rounded()))%" }

    /// A greeting for the hour of the day (0 to 23).
    public static func greeting(hour: Int) -> String {
        switch hour {
        case 5...11: return "Good morning"
        case 12...16: return "Good afternoon"
        case 17...21: return "Good evening"
        default: return "Hello"
        }
    }

    /// How far away an event is, in words: "In 12 days", "Tomorrow", "Happening now", "Ended".
    public static func countdown(_ event: Event, today: Int) -> String {
        let days = event.startEpochDay - today
        if event.isOver(today) { return "Ended" }
        if days <= 0 { return event.startEpochDay == event.endEpochDay ? "Today" : "Happening now" }
        if days == 1 { return "Tomorrow" }
        if days < 14 { return "In \(days) days" }
        if days < 60 { return "In \(days / 7) weeks" }
        return "In \(days / 30) months"
    }
}
