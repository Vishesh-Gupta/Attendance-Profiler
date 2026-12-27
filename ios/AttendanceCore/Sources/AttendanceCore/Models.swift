import Foundation

// These mirror the Android app's models (app/src/main/java/.../data/Models.kt) and the Firestore
// layout in firebase/firestore.rules. Raw values are the strings stored in Firestore.

public enum Role: String, CaseIterable, Sendable {
    case participant = "PARTICIPANT"
    case judge = "JUDGE"
    case volunteer = "VOLUNTEER"
    case organizer = "ORGANIZER"

    public var label: String {
        switch self {
        case .participant: return "Participant"
        case .judge: return "Judge"
        case .volunteer: return "Volunteer"
        case .organizer: return "Organizer"
        }
    }

    /// Volunteers and organizers run check-in, so they can look people up.
    public var canCheckIn: Bool { self == .volunteer || self == .organizer }
    /// Only organizers see everyone's profiles, attendance stats and all scores.
    public var canSeeEveryone: Bool { self == .organizer }
    public var canManageEvents: Bool { self == .organizer }
    /// Judges score the projects organizers assign to them.
    public var canJudge: Bool { self == .judge }

    public static func parse(_ value: String?) -> Role { value.flatMap(Role.init(rawValue:)) ?? .participant }
}

public struct UserProfile: Identifiable, Hashable, Sendable {
    public var uid: String
    public var name: String
    public var email: String
    public var organization: String
    public var role: Role
    public var id: String { uid }

    public init(uid: String, name: String, email: String, organization: String, role: Role) {
        self.uid = uid; self.name = name; self.email = email; self.organization = organization; self.role = role
    }
}

/// Dates are whole days since 1970-01-01 in the viewer's calendar, the same as Android's epoch days.
public struct Event: Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var location: String
    public var startEpochDay: Int
    /// Inclusive; equal to `startEpochDay` for one-day events.
    public var endEpochDay: Int
    public var description: String

    public init(id: String, name: String, location: String = "", startEpochDay: Int, endEpochDay: Int? = nil, description: String = "") {
        self.id = id; self.name = name; self.location = location
        self.startEpochDay = startEpochDay; self.endEpochDay = endEpochDay ?? startEpochDay; self.description = description
    }

    /// Keep in sync with firebase/firestore.rules (beforeTeamDeadline) and functions/emails.js.
    public static let teamLockDays = 14
    /// Keep in sync with firebase/firestore.rules (checkInOpen).
    public static let checkInEarlyDays = 1
    /// Keep in sync with firebase/firestore.rules (eventFields).
    public static let maxExtraDays = 31

    public func isOver(_ today: Int) -> Bool { endEpochDay < today }
    public func isOn(_ day: Int) -> Bool { (startEpochDay...max(startEpochDay, endEpochDay)).contains(day) }
    /// Last day teams can be created, joined or left, and approved people can withdraw.
    public var teamDeadlineEpochDay: Int { startEpochDay - Event.teamLockDays }
    /// True until the team deadline has passed. After it, teams are locked and nobody accepted can back out.
    public func teamsOpen(_ today: Int) -> Bool { today <= teamDeadlineEpochDay }
    /// First day the check-in desk is open: the day before the event, for early badge pickup.
    public var checkInOpensEpochDay: Int { startEpochDay - Event.checkInEarlyDays }
    /// People can be checked in from `checkInOpensEpochDay` until the event ends.
    public func checkInOpen(_ today: Int) -> Bool { today >= checkInOpensEpochDay && today <= endEpochDay }
}

public enum CheckInMethod: String, Sendable {
    case qr = "QR"
    case manual = "MANUAL"
}

public struct CheckIn: Hashable, Sendable {
    public var eventId: String
    public var userId: String
    public var checkedInAt: Date
    public var checkedInBy: String
    public var method: CheckInMethod

    public init(eventId: String, userId: String, checkedInAt: Date = Date(timeIntervalSince1970: 0), checkedInBy: String = "", method: CheckInMethod = .manual) {
        self.eventId = eventId; self.userId = userId; self.checkedInAt = checkedInAt; self.checkedInBy = checkedInBy; self.method = method
    }
}

/// An application to attend an event. Organizers review each one and the applicant is emailed the
/// decision. Approved applicants confirm their spot with the button in that email; only confirmed
/// people can form teams or be checked in.
public enum RegistrationStatus: String, CaseIterable, Sendable {
    case pending = "PENDING"
    case approved = "APPROVED"
    case confirmed = "CONFIRMED"
    case waitlisted = "WAITLISTED"
    case declined = "DECLINED"

    public var label: String {
        switch self {
        case .pending: return "Pending review"
        case .approved: return "Approved, awaiting confirmation"
        case .confirmed: return "Confirmed"
        case .waitlisted: return "Waitlisted"
        case .declined: return "Declined"
        }
    }

    /// Registrations from before applications were reviewed have no status.
    public static func parse(_ value: String?) -> RegistrationStatus { value.flatMap(RegistrationStatus.init(rawValue:)) ?? .pending }
}

public struct Registration: Hashable, Sendable {
    public var eventId: String
    public var userId: String
    public var status: RegistrationStatus
    public var registeredAt: Date
    /// The last decision the applicant was emailed about, set by the onRegistrationDecision function.
    public var notifiedStatus: RegistrationStatus?
    /// "email" when the applicant confirmed with the email button; nil if an organizer did it.
    public var confirmedVia: String?

    public var confirmed: Bool { status == .confirmed }

    public init(eventId: String, userId: String, status: RegistrationStatus, registeredAt: Date = Date(timeIntervalSince1970: 0),
                notifiedStatus: RegistrationStatus? = nil, confirmedVia: String? = nil) {
        self.eventId = eventId; self.userId = userId; self.status = status; self.registeredAt = registeredAt
        self.notifiedStatus = notifiedStatus; self.confirmedVia = confirmedVia
    }
}

public enum CheckInResult: Sendable {
    case checkedIn(UserProfile)
    case alreadyCheckedIn(UserProfile)
    /// Participants must have confirmed their spot; the status is nil if they never applied.
    case notApproved(UserProfile, RegistrationStatus?)
    case unknownUser
}

public struct TeamMember: Identifiable, Hashable, Sendable {
    public var uid: String
    public var name: String
    public var id: String { uid }
    public init(uid: String, name: String) { self.uid = uid; self.name = name }
}

/// A team's project, stored at events/{eventId}/projects/{id}. The id doubles as the team code that
/// teammates use to join. Each member registered and checked in individually.
public struct Project: Identifiable, Hashable, Sendable {
    public var id: String
    public var eventId: String
    public var title: String
    public var description: String
    public var link: String
    public var members: [TeamMember]
    public var createdBy: String
    public var assignedJudges: [String]
    public var updatedAt: Date

    /// Keep in sync with firebase/firestore.rules.
    public static let maxTeamSize = 4

    public var memberIds: [String] { members.map(\.uid) }
    public var teamLabel: String { members.map(\.name).joined(separator: ", ") }

    public init(id: String, eventId: String, title: String, description: String = "", link: String = "", members: [TeamMember] = [],
                createdBy: String = "", assignedJudges: [String] = [], updatedAt: Date = Date(timeIntervalSince1970: 0)) {
        self.id = id; self.eventId = eventId; self.title = title; self.description = description; self.link = link
        self.members = members; self.createdBy = createdBy; self.assignedJudges = assignedJudges; self.updatedAt = updatedAt
    }
}

public enum Criterion: String, CaseIterable, Sendable {
    case innovation, technical, design, impact

    public var label: String {
        switch self {
        case .innovation: return "Innovation"
        case .technical: return "Technical difficulty"
        case .design: return "Design"
        case .impact: return "Impact"
        }
    }
}

/// One judge's score for one project. Each criterion is 1–10.
public struct Score: Hashable, Sendable {
    public var eventId: String
    public var projectId: String
    public var judgeId: String
    public var values: [Criterion: Int]
    public var comment: String

    public static let min = 1
    public static let max = 10
    public static var maxTotal: Int { max * Criterion.allCases.count }

    public var total: Int { values.values.reduce(0, +) }

    public init(eventId: String, projectId: String, judgeId: String, values: [Criterion: Int], comment: String = "") {
        self.eventId = eventId; self.projectId = projectId; self.judgeId = judgeId; self.values = values; self.comment = comment
    }
}

/// One row of a published leaderboard. Unscored projects have no rank or average.
public struct ResultEntry: Identifiable, Hashable, Sendable {
    public var projectId: String
    public var title: String
    public var members: [String]
    public var rank: Int?
    public var average: Double?
    public var judgeCount: Int
    public var id: String { projectId }

    public init(projectId: String, title: String, members: [String], rank: Int?, average: Double?, judgeCount: Int) {
        self.projectId = projectId; self.title = title; self.members = members; self.rank = rank; self.average = average; self.judgeCount = judgeCount
    }
}

public struct PublishedResults: Hashable, Sendable {
    public var entries: [ResultEntry]
    public var publishedAt: Date
    public init(entries: [ResultEntry], publishedAt: Date) { self.entries = entries; self.publishedAt = publishedAt }
}
