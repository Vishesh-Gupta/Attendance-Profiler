import SwiftUI
import UIKit
import AttendanceCore

/// One event: what it is, where the viewer stands with it, and for staff the check-in desk.
struct EventDetailView: View {
    let eventId: String
    let me: UserProfile
    @StateObject private var event: Live<Event?>
    @StateObject private var allEvents: Live<[Event]>
    @StateObject private var checkIns: Live<[CheckIn]>
    @StateObject private var registrations: Live<[Registration]>
    @StateObject private var users: Live<[UserProfile]>
    @StateObject private var team: Live<Project?>
    @StateObject private var projects: Live<[Project]>
    @StateObject private var results: Live<PublishedResults?>
    @State private var message: String?
    @State private var busy = false
    /// Result of the latest check-in attempt, shown prominently at the check-in desk.
    @State private var lastScan: EventScanOutcome?
    @State private var scanning = false
    @State private var confirmDelete = false
    @Environment(\.dismiss) private var dismiss
    private let repository = Services.shared.repository

    init(eventId: String, me: UserProfile) {
        self.eventId = eventId
        self.me = me
        let repository = Services.shared.repository
        let role = me.role
        _event = StateObject(wrappedValue: repository.liveEvent(eventId))

        // Organizers profile people across every event; volunteers only need this event's desk.
        let allEvents: Live<[Event]> = role.canSeeEveryone ? repository.liveEvents() : Live(constant: [])
        let checkIns: Live<[CheckIn]>
        let registrations: Live<[Registration]>
        if role.canSeeEveryone {
            checkIns = repository.liveAllCheckIns()
            registrations = repository.liveAllRegistrations()
        } else if role.canCheckIn {
            checkIns = repository.liveCheckIns(forEvent: eventId)
            registrations = repository.liveRegistrations(forEvent: eventId)
        } else {
            checkIns = repository.liveCheckIns(of: me.uid)
            registrations = repository.liveRegistrations(of: me.uid)
        }
        let users: Live<[UserProfile]> = role.canCheckIn ? repository.liveUsers() : Live(constant: [me])
        let projects: Live<[Project]>
        if role.canSeeEveryone {
            projects = repository.liveProjects(forEvent: eventId)
        } else if role.canJudge {
            projects = repository.liveAssignedProjects(judgeId: me.uid, eventId: eventId)
        } else {
            projects = Live(constant: [])
        }
        _allEvents = StateObject(wrappedValue: allEvents)
        _checkIns = StateObject(wrappedValue: checkIns)
        _registrations = StateObject(wrappedValue: registrations)
        _users = StateObject(wrappedValue: users)
        _team = StateObject(wrappedValue: repository.liveTeam(eventId: eventId, uid: me.uid))
        _projects = StateObject(wrappedValue: projects)
        _results = StateObject(wrappedValue: repository.liveResults(eventId: eventId))
    }

    // MARK: Derived

    private var loaded: Bool {
        event.loaded && allEvents.loaded && checkIns.loaded && registrations.loaded && users.loaded
    }

    private var currentEvent: Event? { event.present() }
    private var myTeam: Project? { team.present() }
    private var resultsPublished: Bool {
        let published: PublishedResults? = results.present()
        return published != nil
    }

    /// The signed-in person's application, or nil if they haven't applied.
    private var myStatus: RegistrationStatus? {
        registrations.or([]).first { $0.eventId == eventId && $0.userId == me.uid }?.status
    }

    private var checkedIn: Bool {
        checkIns.or([]).contains { $0.eventId == eventId && $0.userId == me.uid }
    }

    private var usersById: [String: UserProfile] {
        Dictionary(users.or([]).map { ($0.uid, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// Check-in staff only, most recent first.
    private var arrivals: [EventArrival] {
        guard me.role.canCheckIn else { return [] }
        let byId = usersById
        return checkIns.or([])
            .filter { $0.eventId == eventId }
            .sorted { $0.checkedInAt > $1.checkedInAt }
            .map { EventArrival(user: byId[$0.userId], checkIn: $0) }
    }

    /// Check-in staff only: application status by uid, to see who can be checked in.
    private var applications: [String: RegistrationStatus] {
        guard me.role.canCheckIn else { return [:] }
        var result: [String: RegistrationStatus] = [:]
        for registration in registrations.or([]) where registration.eventId == eventId {
            result[registration.userId] = registration.status
        }
        return result
    }

    /// Organizers only.
    private func summary(_ event: Event) -> EventSummary? {
        guard me.role.canSeeEveryone else { return nil }
        return Profiler.summarize(
            event: event,
            allEvents: allEvents.or([]),
            users: usersById,
            allCheckIns: checkIns.or([]),
            allRegistrations: registrations.or([])
        )
    }

    // MARK: Body

    var body: some View {
        content
            .navigationTitle(currentEvent?.name ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if me.role.canManageEvents && currentEvent != nil {
                        NavigationLink(value: Route.eventEditor(eventId: eventId)) {
                            Image(systemName: "pencil")
                        }
                        .accessibilityLabel("Edit event")
                        Button { confirmDelete = true } label: {
                            Image(systemName: "trash")
                        }
                        .accessibilityLabel("Delete event")
                        .disabled(busy)
                    }
                }
            }
            .alert("Delete event?", isPresented: $confirmDelete) {
                Button("Delete", role: .destructive) { deleteEvent() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("All applications, check-ins, teams, scores and results for this event will be removed for everyone.")
            }
            .sheet(isPresented: $scanning) {
                QRScannerSheet(title: "Scan QR pass") { payload in
                    onScanned(payload)
                }
            }
            .messageBanner($message)
            .appScreen()
    }

    @ViewBuilder
    private var content: some View {
        if !loaded {
            LoadingView()
        } else if let current = currentEvent {
            ScreenScroll {
                overview(current)
                roleCards(current)
                desk(current)
            }
        } else {
            Text("This event no longer exists.")
                .font(.subheadline)
                .foregroundStyle(Palette.onSurface)
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    @ViewBuilder
    private func overview(_ event: Event) -> some View {
        let today = EpochDay.today()
        EventHero(event: event, today: today)
        if !event.description.isEmpty {
            EventDescription(text: event.description)
        }
        // Staff are checked in without applying, so only participants (and anyone who applied
        // before becoming staff) see the application card.
        if me.role == .participant || myStatus != nil || checkedIn {
            EventMyStatusCard(
                status: myStatus,
                email: me.email,
                checkedIn: checkedIn,
                upcoming: !event.isOver(today),
                canWithdraw: event.teamsOpen(today),
                onTeam: myTeam != nil,
                busy: busy,
                onSetRegistered: { register in setRegistered(register) },
                onResendEmail: { resendConfirmationEmail() }
            )
        }
    }

    @ViewBuilder
    private func roleCards(_ event: Event) -> some View {
        let today = EpochDay.today()
        if me.role.canSeeEveryone {
            EventApplicationsCard(eventId: eventId, statuses: Array(applications.values))
        }
        if resultsPublished {
            NavigationLink(value: Route.results(eventId: eventId)) {
                Label("See results", systemImage: "star.fill").frame(maxWidth: .infinity)
            }
            .buttonStyle(.primary)
        }
        if me.role == .participant {
            EventTeamCard(
                eventId: eventId,
                team: myTeam,
                status: myStatus,
                eventOver: event.isOver(today),
                teamsOpen: event.teamsOpen(today)
            )
        }
        if me.role.canSeeEveryone || me.role.canJudge {
            EventProjectsCard(eventId: eventId, count: projects.or([]).count, judging: me.role.canJudge)
        }
    }

    @ViewBuilder
    private func desk(_ event: Event) -> some View {
        if me.role.canCheckIn {
            let canApprove = me.role.canSeeEveryone
            let arrived = arrivals
            EventCheckInDesk(
                event: event,
                lastScan: lastScan,
                canApprove: canApprove,
                busy: busy,
                onScan: { scanning = true },
                onDismiss: { withAnimation { lastScan = nil } },
                onApproveAndCheckIn: { user, method in approveAndCheckIn(user, method) }
            )
            if event.checkInOpen(EpochDay.today()) {
                EventManualCheckIn(
                    people: users.or([]),
                    applications: applications,
                    checkedInIds: Set(arrived.map(\.id)),
                    canApprove: canApprove,
                    busy: busy,
                    onCheckIn: { user in checkIn(user.uid, .manual) },
                    onApproveAndCheckIn: { user in approveAndCheckIn(user, .manual) }
                )
            }
            EventAttendance(
                summary: summary(event),
                arrivals: arrived,
                canOpenPeople: canApprove,
                busy: busy,
                onUndo: { uid in undoCheckIn(uid) }
            )
        }
    }

    // MARK: Actions

    /// Runs a write, reporting any failure in the banner.
    private func run(_ work: @escaping @MainActor () async throws -> Void) {
        busy = true
        Task { @MainActor in
            do { try await work() } catch { message = userMessage(error) }
            busy = false
        }
    }

    private func setRegistered(_ register: Bool) {
        run {
            if register {
                try await repository.register(eventId: eventId, uid: me.uid)
            } else {
                try await repository.unregister(eventId: eventId, uid: me.uid)
            }
        }
    }

    private func resendConfirmationEmail() {
        run {
            try await repository.resendConfirmationEmail(eventId: eventId, uid: me.uid)
            message = "Sent. Check your email for the Confirm button."
        }
    }

    private func undoCheckIn(_ userId: String) {
        run { try await repository.undoCheckIn(eventId: eventId, userId: userId) }
    }

    private func deleteEvent() {
        run {
            try await repository.deleteEvent(eventId)
            dismiss()
        }
    }

    private func onScanned(_ payload: String) {
        if let uid = QrPass.decode(payload) {
            checkIn(uid, .qr)
        } else {
            show(.notAPass)
        }
    }

    private func checkIn(_ userId: String, _ method: CheckInMethod) {
        busy = true
        Task { @MainActor in
            do {
                let result = try await repository.checkIn(eventId: eventId, userId: userId, checkedInBy: me.uid, method: method)
                show(.done(result, method))
            } catch {
                show(.failed(userMessage(error)))
            }
            busy = false
        }
    }

    /// Organizers only, at the desk: marks the person confirmed (they're here, so there's nothing to
    /// confirm by email) and checks them in. They're emailed a confirmation receipt.
    private func approveAndCheckIn(_ user: UserProfile, _ method: CheckInMethod) {
        let applied = applications[user.uid] != nil
        busy = true
        Task { @MainActor in
            do {
                if applied {
                    try await repository.setRegistrationStatus(eventId: eventId, uid: user.uid, status: .confirmed, reviewer: me.uid)
                } else {
                    try await repository.registerOnBehalf(eventId: eventId, uid: user.uid, status: .confirmed, reviewer: me.uid)
                }
                let result = try await repository.checkIn(eventId: eventId, userId: user.uid, checkedInBy: me.uid, method: method)
                show(.done(result, method))
            } catch {
                show(.failed(userMessage(error)))
            }
            busy = false
        }
    }

    /// Shows the outcome with a buzz the volunteer can feel without looking: one kind for "in",
    /// others for "wait" and "stop".
    private func show(_ outcome: EventScanOutcome) {
        withAnimation { lastScan = outcome }
        let feedback: UINotificationFeedbackGenerator.FeedbackType
        switch outcome.tone {
        case .good: feedback = .success
        case .caution: feedback = .warning
        case .bad: feedback = .error
        }
        UINotificationFeedbackGenerator().notificationOccurred(feedback)
    }
}
