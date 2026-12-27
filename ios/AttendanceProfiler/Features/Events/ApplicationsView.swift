import SwiftUI
import AttendanceCore

private struct Applicant: Identifiable {
    let user: UserProfile?
    let registration: Registration
    /// Attendance at other events, to spot frequent no-shows.
    let history: AttendanceProfile
    var id: String { registration.userId }
}

/// A decision waiting for the organizer to confirm it.
private struct PendingDecision {
    let uid: String
    let name: String?
    let email: String?
    let status: RegistrationStatus
}

private func decisionVerb(_ status: RegistrationStatus) -> String {
    switch status {
    case .approved: return "Approve"
    case .confirmed: return "Mark confirmed"
    case .waitlisted: return "Waitlist"
    case .declined: return "Decline"
    case .pending: return "Move back to pending"
    }
}

/// Organizers review one event's applications. Each decision emails the applicant (via the
/// onRegistrationDecision Cloud Function). Attendance history helps spot frequent no-shows.
struct ApplicationsView: View {
    let eventId: String
    let me: UserProfile
    @StateObject private var event: Live<Event?>
    @StateObject private var events: Live<[Event]>
    @StateObject private var users: Live<[UserProfile]>
    @StateObject private var checkIns: Live<[CheckIn]>
    @StateObject private var registrations: Live<[Registration]>
    @State private var filter: RegistrationStatus = .pending
    @State private var pending: PendingDecision?
    @State private var confirming = false
    @State private var busy = false
    @State private var message: String?
    private let repository = Services.shared.repository

    init(eventId: String, me: UserProfile) {
        self.eventId = eventId
        self.me = me
        let repository = Services.shared.repository
        // Only organizers may read everyone's applications and history.
        let allowed = me.role.canSeeEveryone
        let users: Live<[UserProfile]> = allowed ? repository.liveUsers() : Live(constant: [])
        let checkIns: Live<[CheckIn]> = allowed ? repository.liveAllCheckIns() : Live(constant: [])
        let registrations: Live<[Registration]> = allowed ? repository.liveAllRegistrations() : Live(constant: [])
        _event = StateObject(wrappedValue: repository.liveEvent(eventId))
        _events = StateObject(wrappedValue: repository.liveEvents())
        _users = StateObject(wrappedValue: users)
        _checkIns = StateObject(wrappedValue: checkIns)
        _registrations = StateObject(wrappedValue: registrations)
    }

    private var loaded: Bool {
        event.loaded && events.loaded && users.loaded && checkIns.loaded && registrations.loaded
    }

    private var eventName: String? {
        let current: Event? = event.present()
        return current?.name
    }

    private var applicants: [Applicant] {
        let usersById = Dictionary(users.or([]).map { ($0.uid, $0) }, uniquingKeysWith: { first, _ in first })
        // History from other events only, so this application doesn't count against them.
        let otherEvents = events.or([]).filter { $0.id != eventId }
        let allCheckIns = checkIns.or([])
        let allRegistrations = registrations.or([])
        let today = EpochDay.today()
        return allRegistrations
            .filter { $0.eventId == eventId }
            .sorted { $0.registeredAt < $1.registeredAt }
            .map { registration -> Applicant in
                Applicant(
                    user: usersById[registration.userId],
                    registration: registration,
                    history: Profiler.profile(userId: registration.userId, allEvents: otherEvents, checkIns: allCheckIns, registrations: allRegistrations, today: today)
                )
            }
    }

    var body: some View {
        content
            .navigationTitle(eventName.map { "\($0) applications" } ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .alert(dialogTitle, isPresented: $confirming, presenting: pending) { decision in
                Button(decisionVerb(decision.status)) { decide(decision) }
                Button("Cancel", role: .cancel) {}
            } message: { decision in
                Text(dialogMessage(decision))
            }
            .messageBanner($message)
            .appScreen()
    }

    @ViewBuilder
    private var content: some View {
        if loaded {
            let all = applicants
            let visible = all.filter { $0.registration.status == filter }
            ScreenScroll {
                ApplicationFilters(filter: $filter, statuses: all.map(\.registration.status))
                if visible.isEmpty {
                    Text("No \(filter.label.lowercased()) applications.")
                        .font(.subheadline)
                        .foregroundStyle(Palette.onSurfaceVariant)
                        .padding(.vertical, 8)
                }
                ForEach(visible) { applicant in
                    ApplicantCard(applicant: applicant, busy: busy) { status in
                        pending = PendingDecision(uid: applicant.id, name: applicant.user?.name, email: applicant.user?.email, status: status)
                        confirming = true
                    }
                }
            }
        } else {
            LoadingView()
        }
    }

    private var dialogTitle: String {
        guard let pending else { return "" }
        return "\(decisionVerb(pending.status)) \(pending.name ?? "this person")?"
    }

    private func dialogMessage(_ decision: PendingDecision) -> String {
        let name = decision.name ?? "this person"
        let email = decision.email ?? "their account email"
        switch decision.status {
        case .pending:
            return "Their application goes back to pending. No email is sent, and any confirmation link they have stops working."
        case .approved:
            return "\(name) will be emailed at \(email) with a button to confirm their spot. They can't form a team or check in until they confirm."
        case .confirmed:
            return "Use this if \(name) confirmed another way (for example by replying to you). They'll be emailed a confirmation."
        case .waitlisted, .declined:
            return "\(name) will be emailed at \(email)."
        }
    }

    private func decide(_ decision: PendingDecision) {
        busy = true
        Task { @MainActor in
            do {
                try await repository.setRegistrationStatus(eventId: eventId, uid: decision.uid, status: decision.status, reviewer: me.uid)
            } catch {
                message = userMessage(error)
            }
            busy = false
        }
    }
}

/// One chip per status with how many applications are in it.
private struct ApplicationFilters: View {
    @Binding var filter: RegistrationStatus
    let statuses: [RegistrationStatus]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(RegistrationStatus.allCases, id: \.self) { status in
                    chip(status)
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func chip(_ status: RegistrationStatus) -> some View {
        let selected = filter == status
        let count = statuses.filter { $0 == status }.count
        return Button {
            filter = status
        } label: {
            Text("\(status.label) (\(count))")
                .font(.caption.weight(.medium))
                .foregroundStyle(selected ? Palette.onSecondaryContainer : Palette.onSurfaceVariant)
                .padding(.horizontal, 12)
                .frame(minHeight: 30)
                .background(Capsule().fill(selected ? Palette.secondaryContainer : Color.clear))
                .overlay(Capsule().stroke(selected ? Color.clear : Palette.outlineVariant, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct ApplicantCard: View {
    let applicant: Applicant
    let busy: Bool
    let onDecide: (RegistrationStatus) -> Void

    private var registration: Registration { applicant.registration }

    private var contact: String {
        var parts: [String] = []
        if let user = applicant.user {
            parts.append(user.email)
            if !user.organization.isEmpty { parts.append(user.organization) }
        }
        return parts.joined(separator: " · ")
    }

    private var previously: String {
        let history = applicant.history
        if history.eligibleEvents == 0 { return "No previous events." }
        return "Previously: \(history.eventsAttended) attended · \(Format.percent(history.attendanceRate)) attendance · \(history.noShows) no-show(s)"
    }

    private var emailStatus: String {
        let status = registration.status
        let notified = registration.notifiedStatus == status
        switch status {
        case .pending:
            return "Not reviewed yet."
        case .approved where notified:
            return "Approval emailed. Waiting for them to confirm."
        case .confirmed:
            return (registration.confirmedVia == "email" ? "Confirmed from the email." : "Marked confirmed by an organizer.")
                + (notified ? " Receipt emailed." : "")
        default:
            return notified ? "Emailed: \(status.label.lowercased())." : "Sending email…"
        }
    }

    private var choices: [RegistrationStatus] {
        RegistrationStatus.allCases.filter { $0 != registration.status && $0 != .pending }
    }

    var body: some View {
        AppCard(padding: 12) {
            VStack(alignment: .leading, spacing: 5) {
                // The person's row opens their profile.
                NavigationLink(value: Route.person(uid: registration.userId)) {
                    HStack(spacing: 8) {
                        EventPersonLine(name: applicant.user?.name ?? "", title: applicant.user?.name ?? "Unknown account", detail: contact)
                        Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Palette.outline)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Open profile")
                FlowLayout(spacing: 6) {
                    StatusPill(status: registration.status)
                    TierBadge(tier: applicant.history.tier)
                }
                Text(previously)
                    .font(.caption)
                    .foregroundStyle(applicant.history.noShows > 0 ? Palette.error : Palette.onSurfaceVariant)
                Text("Applied \(registration.registeredAt.formatted(date: .abbreviated, time: .shortened)) · \(emailStatus)")
                    .font(.caption)
                    .foregroundStyle(Palette.onSurfaceVariant)
                decisions
            }
        }
    }

    /// Wraps onto more lines rather than running off the edge of the card.
    private var decisions: some View {
        FlowLayout(spacing: 6) {
            ForEach(choices, id: \.self) { status in
                Button(status == .confirmed ? "Confirm" : decisionVerb(status)) { onDecide(status) }
                    .buttonStyle(.outline)
            }
            if registration.status != .pending {
                Button("Undo") { onDecide(.pending) }
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 8)
                    .frame(minHeight: 34)
            }
        }
        .padding(.top, 2)
        .disabled(busy)
    }
}
