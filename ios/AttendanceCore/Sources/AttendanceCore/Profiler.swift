import Foundation

public enum AttendanceTier: Sendable {
    case none, firstTimer, returning, veteran

    public var label: String {
        switch self {
        case .none: return "No attendance yet"
        case .firstTimer: return "First-timer"
        case .returning: return "Returning"
        case .veteran: return "Veteran"
        }
    }
}

public enum TimelineStatus: Sendable { case attended, noShow, missed }

/// One row of a person's timeline: every event since they first engaged, attended or not.
public struct TimelineEntry: Identifiable, Hashable, Sendable {
    public var event: Event
    public var status: TimelineStatus
    public var id: String { event.id }
}

public struct AttendanceProfile: Sendable {
    public var eventsAttended = 0
    /// Events the person could have attended: from their first registration or check-in up to today.
    public var eligibleEvents = 0
    public var attendanceRate = 0.0
    /// Past events they registered for but didn't check in to.
    public var noShows = 0
    public var currentStreak = 0
    public var longestStreak = 0
    public var firstSeen: Event?
    public var lastSeen: Event?
    public var tier = AttendanceTier.none
    /// Most recent first.
    public var timeline: [TimelineEntry] = []

    public static let empty = AttendanceProfile()
}

public struct EventSummary: Sendable {
    /// Confirmed spots.
    public var registered: Int
    public var checkedIn: Int
    public var firstTimers: Int
    public var returning: Int
    /// Checked in without a confirmed spot (judges, volunteers, organizers).
    public var walkIns: Int
    /// Confirmed people who haven't checked in.
    public var notYetArrived: Int
    public var byRole: [Role: Int]
}

/// Works out attendance profiles. The same rules as the Android app's AttendanceProfiler.
public enum Profiler {
    private static func chronological(_ a: Event, _ b: Event) -> Bool {
        (a.startEpochDay, a.id) < (b.startEpochDay, b.id)
    }

    public static func tier(for eventsAttended: Int) -> AttendanceTier {
        switch eventsAttended {
        case ...0: return .none
        case 1: return .firstTimer
        case 2...3: return .returning
        default: return .veteran
        }
    }

    /// Builds a person's profile. Events before their first engagement don't count against them, and
    /// events that haven't ended by `today` only count once they've checked in. An event is a no-show
    /// once it has ended without a check-in from someone who registered.
    public static func profile(allEvents: [Event], attendedEventIds: Set<String>, registeredEventIds: Set<String>, today: Int) -> AttendanceProfile {
        func status(of event: Event) -> TimelineStatus? {
            if attendedEventIds.contains(event.id) { return .attended }
            if !event.isOver(today) { return nil } // ongoing or upcoming: no verdict yet
            return registeredEventIds.contains(event.id) ? .noShow : .missed
        }
        let sorted = allEvents.sorted(by: chronological)
        guard let firstIndex = sorted.firstIndex(where: { event in
            let s = status(of: event)
            return s == .attended || s == .noShow
        }) else { return .empty }

        let eligible: [TimelineEntry] = sorted[firstIndex...].compactMap { event in
            status(of: event).map { TimelineEntry(event: event, status: $0) }
        }
        var longest = 0
        var run = 0
        for entry in eligible {
            run = entry.status == .attended ? run + 1 : 0
            longest = max(longest, run)
        }
        let current = eligible.reversed().prefix { $0.status == .attended }.count
        let attended = eligible.filter { $0.status == .attended }
        return AttendanceProfile(
            eventsAttended: attended.count,
            eligibleEvents: eligible.count,
            attendanceRate: Double(attended.count) / Double(eligible.count),
            noShows: eligible.filter { $0.status == .noShow }.count,
            currentStreak: current,
            longestStreak: longest,
            firstSeen: attended.first?.event,
            lastSeen: attended.last?.event,
            tier: tier(for: attended.count),
            timeline: eligible.reversed()
        )
    }

    public static func profile(userId: String, allEvents: [Event], checkIns: [CheckIn], registrations: [Registration], today: Int) -> AttendanceProfile {
        profile(
            allEvents: allEvents,
            attendedEventIds: Set(checkIns.filter { $0.userId == userId }.map(\.eventId)),
            // Only confirmed spots mean someone was expected; others can't be no-shows.
            registeredEventIds: Set(registrations.filter { $0.userId == userId && $0.confirmed }.map(\.eventId)),
            today: today
        )
    }

    /// Summarizes who showed up to `event`: first-timers have no check-in at any earlier event.
    public static func summarize(event: Event, allEvents: [Event], users: [String: UserProfile], allCheckIns: [CheckIn], allRegistrations: [Registration]) -> EventSummary {
        let earlierEventIds = Set(allEvents.filter { chronological($0, event) }.map(\.id))
        let returningIds = Set(allCheckIns.filter { earlierEventIds.contains($0.eventId) }.map(\.userId))
        let checkedInIds = Set(allCheckIns.filter { $0.eventId == event.id }.map(\.userId))
        let registeredIds = Set(allRegistrations.filter { $0.eventId == event.id && $0.confirmed }.map(\.userId))
        let returning = checkedInIds.filter(returningIds.contains).count
        var byRole: [Role: Int] = [:]
        for id in checkedInIds { if let role = users[id]?.role { byRole[role, default: 0] += 1 } }
        return EventSummary(
            registered: registeredIds.count,
            checkedIn: checkedInIds.count,
            firstTimers: checkedInIds.count - returning,
            returning: returning,
            walkIns: checkedInIds.subtracting(registeredIds).count,
            notYetArrived: registeredIds.subtracting(checkedInIds).count,
            byRole: byRole
        )
    }
}
