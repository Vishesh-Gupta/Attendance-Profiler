import SwiftUI
import AttendanceCore

/// The Home tab: a greeting, the next event and what to do about it, the check-in pass, numbers
/// for the person's role, and their attendance history.
struct HomeView: View {
    let me: UserProfile
    @EnvironmentObject private var session: Session
    @EnvironmentObject private var tabs: TabSelection

    @StateObject private var events: Live<[Event]>
    @StateObject private var myCheckIns: Live<[CheckIn]>
    @StateObject private var myRegistrations: Live<[Registration]>
    // Each role only loads what it is allowed to read; the rest stay empty.
    @StateObject private var myProjects: Live<[Project]>
    @StateObject private var assigned: Live<[Project]>
    @StateObject private var myScores: Live<[Score]>
    @StateObject private var allCheckIns: Live<[CheckIn]>
    @StateObject private var allRegistrations: Live<[Registration]>
    @StateObject private var allProjects: Live<[Project]>
    @StateObject private var users: Live<[UserProfile]>

    @State private var showPass = false
    @State private var showSettings = false
    @State private var message: String?

    init(me: UserProfile) {
        self.me = me
        let repository = Services.shared.repository
        let role = me.role
        _events = StateObject(wrappedValue: repository.liveEvents())
        _myCheckIns = StateObject(wrappedValue: repository.liveCheckIns(of: me.uid))
        _myRegistrations = StateObject(wrappedValue: repository.liveRegistrations(of: me.uid))
        _myProjects = StateObject(wrappedValue: role == .participant ? repository.liveProjects(of: me.uid) : Live(constant: []))
        _assigned = StateObject(wrappedValue: role == .judge ? repository.liveAssignedProjects(judgeId: me.uid) : Live(constant: []))
        _myScores = StateObject(wrappedValue: role == .judge ? repository.liveScores(by: me.uid) : Live(constant: []))
        _allCheckIns = StateObject(wrappedValue: role.canCheckIn ? repository.liveAllCheckIns() : Live(constant: []))
        _allRegistrations = StateObject(wrappedValue: role == .organizer ? repository.liveAllRegistrations() : Live(constant: []))
        _allProjects = StateObject(wrappedValue: role == .organizer ? repository.liveAllProjects() : Live(constant: []))
        _users = StateObject(wrappedValue: role == .organizer ? repository.liveUsers() : Live(constant: []))
    }

    private var today: Int { EpochDay.today() }

    private var profile: AttendanceProfile {
        Profiler.profile(userId: me.uid, allEvents: events.or([]), checkIns: myCheckIns.or([]), registrations: myRegistrations.or([]), today: today)
    }

    private var nextUp: NextUp? {
        NextUp.find(events: events.or([]), checkIns: myCheckIns.or([]), registrations: myRegistrations.or([]), today: today)
    }

    /// Organizers see how many applications are waiting on them for the next event.
    private var pending: Int {
        guard me.role.canManageEvents, let eventId = nextUp?.event.id else { return 0 }
        return allRegistrations.or([]).filter { $0.eventId == eventId && $0.status == .pending }.count
    }

    var body: some View {
        ScreenScroll {
            HomeHeader(me: me, onSettings: { showSettings = true }, onSignOut: { session.auth.signOut() })
            if let nextUp {
                NavigationLink(value: Route.event(nextUp.event.id)) {
                    NextUpCard(next: nextUp, me: me, pending: pending, today: today)
                }
                .buttonStyle(.plain)
            }
            // With a glass tab bar the pass button rides on the bar instead.
            if !BottomBar.isGlass {
                Button { showPass = true } label: { PassCard(me: me) }
                    .buttonStyle(.plain)
            }
            // Shown once its numbers have arrived, so it never reads "0 people" while loading.
            if roleLoaded { roleSection }
            if events.loaded && myCheckIns.loaded && myRegistrations.loaded {
                SectionHeader(title: "Your attendance")
                ProfileStatsCard(profile: profile)
                ForEach(profile.timeline) { entry in
                    NavigationLink(value: Route.event(entry.event.id)) { TimelineRow(entry: entry) }
                        .buttonStyle(.plain)
                }
            } else {
                LoadingView()
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .statusBarBackdrop()
        .appScreen()
        .messageBanner($message)
        .sheet(isPresented: $showPass) { PassSheet(me: me) }
        .sheet(isPresented: $showSettings) {
            SettingsSheet(me: me) { name, organization in
                Task {
                    do { try await session.repository.updateProfile(uid: me.uid, name: name, organization: organization) }
                    catch { message = userMessage(error) }
                }
            }
        }
    }

    // MARK: Role numbers

    private var roleLoaded: Bool {
        events.loaded && myProjects.loaded && assigned.loaded && myScores.loaded
            && allCheckIns.loaded && allProjects.loaded && users.loaded
    }

    @ViewBuilder
    private var roleSection: some View {
        switch me.role {
        case .participant:
            SectionHeader(title: "Your projects", actionTitle: "My projects") { tabs.tab = .projects }
            StatGrid(items: [StatItem(label: "Team projects", value: "\(myProjects.or([]).count)", systemImage: "star.fill")])
        case .judge:
            let progress = Judging.progress(judgeId: me.uid, projects: assigned.or([]), scores: myScores.or([]))
            SectionHeader(title: "Your judging", actionTitle: "Go to judging") { tabs.tab = .projects }
            StatGrid(items: [
                StatItem(label: "Assigned", value: "\(progress.total)", systemImage: "star.fill"),
                StatItem(label: "Scored", value: "\(progress.scored)", systemImage: "checkmark"),
                StatItem(label: "Left to score", value: "\(progress.remaining)", systemImage: "pencil"),
            ])
        case .volunteer:
            let mine = allCheckIns.or([]).filter { $0.checkedInBy == me.uid }
            let todayCount = mine.filter { Calendar.current.isDateInToday($0.checkedInAt) }.count
            SectionHeader(title: "Your check-in shifts", actionTitle: "Go to check-in") { tabs.tab = .events }
            StatGrid(items: [
                StatItem(label: "People you checked in", value: "\(mine.count)", systemImage: "person.fill"),
                StatItem(label: "Today", value: "\(todayCount)", systemImage: "calendar"),
            ])
        case .organizer:
            SectionHeader(title: "Overview", actionTitle: "See everyone") { tabs.tab = .people }
            PeopleBreakdownCard(users: users.or([]))
            StatGrid(items: [
                StatItem(label: "Upcoming events", value: "\(events.or([]).filter { !$0.isOver(today) }.count)", systemImage: "calendar"),
                StatItem(label: "Check-ins", value: "\(allCheckIns.or([]).count)", systemImage: "checkmark"),
                StatItem(label: "Projects", value: "\(allProjects.or([]).count)", systemImage: "star.fill"),
            ])
        }
    }
}

/// The event the Home screen leads with, and where this person stands with it.
private struct NextUp {
    let event: Event
    let status: RegistrationStatus?
    let checkedIn: Bool

    /// The soonest event that hasn't ended, preferring one this person has applied to.
    static func find(events: [Event], checkIns: [CheckIn], registrations: [Registration], today: Int) -> NextUp? {
        var status: [String: RegistrationStatus] = [:]
        for registration in registrations { status[registration.eventId] = registration.status }
        let upcoming = events.filter { !$0.isOver(today) }.sorted { $0.startEpochDay < $1.startEpochDay }
        let applied = upcoming.first { event in
            guard let s = status[event.id] else { return false }
            return s != .declined
        }
        guard let event = applied ?? upcoming.first else { return nil }
        return NextUp(event: event, status: status[event.id], checkedIn: checkIns.contains { $0.eventId == event.id })
    }
}

private struct HomeHeader: View {
    let me: UserProfile
    let onSettings: () -> Void
    let onSignOut: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Avatar(name: me.name, size: 48)
            VStack(alignment: .leading, spacing: 1) {
                Text(Format.greeting(hour: Calendar.current.component(.hour, from: Date())))
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Palette.onSurfaceVariant)
                Text(me.name).font(.title3.weight(.bold)).foregroundStyle(Palette.onSurface).lineLimit(2)
                // Wraps under the badge when the two don't fit side by side.
                FlowLayout(spacing: 6) {
                    RoleBadge(role: me.role)
                    Text(me.organization.isEmpty ? me.email : me.organization)
                        .font(.caption)
                        .foregroundStyle(Palette.onSurfaceVariant)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            NeuIconButton(systemImage: "gearshape.fill", label: "Settings", action: onSettings)
            NeuIconButton(systemImage: "rectangle.portrait.and.arrow.right", label: "Sign out", action: onSignOut)
        }
        .padding(.top, 4)
    }
}

/// What's coming up for this person and the one thing they should do about it.
private struct NextUpCard: View {
    let next: NextUp
    let me: UserProfile
    let pending: Int
    let today: Int

    private var event: Event { next.event }
    private var checkInOpens: String { "Check-in starts \(Format.day(event.checkInOpensEpochDay))." }

    private var stepsDone: Int {
        if next.checkedIn { return 4 }
        switch next.status {
        case .confirmed: return 3
        case .approved: return 2
        case .pending, .waitlisted: return 1
        default: return 0
        }
    }

    private var guidance: String {
        if next.checkedIn { return "You're checked in. Have a great event!" }
        switch next.status {
        case nil: return "Applications are open. Tap to apply."
        case .pending: return "Organizers are reviewing your application."
        case .approved: return "You're approved. Confirm your spot with the button in your email."
        case .waitlisted: return "You're on the waitlist. We'll email you if a spot opens."
        case .declined: return "Your application wasn't accepted this time."
        case .confirmed: return event.checkInOpen(today) ? "Check-in is open. Show your pass at the desk." : "You're in. \(checkInOpens)"
        }
    }

    var body: some View {
        HeroCard(accentKey: event.id) {
            HStack {
                Text("NEXT UP").font(.footnote.weight(.bold))
                Spacer()
                Pill(text: Format.countdown(event, today: today), container: Palette.background, content: Palette.onSurface)
            }
        } content: {
            Text(event.name).font(.title3.weight(.bold)).lineLimit(2)
            Text([Format.eventDates(event), event.location].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.subheadline)
            if me.role == .participant || next.status != nil {
                if next.status != .declined {
                    StepTracker(steps: ["Applied", "Approved", "Confirmed", "Checked in"], done: stepsDone).padding(.vertical, 4)
                }
                Text(guidance).font(.footnote)
            } else {
                if pending > 0 {
                    Pill(
                        text: pending == 1 ? "1 application to review" : "\(pending) applications to review",
                        systemImage: "envelope.fill",
                        container: Palette.warningContainer,
                        content: Palette.onWarningContainer
                    )
                }
                Text(event.checkInOpen(today) ? "The check-in desk is open." : checkInOpens).font(.footnote)
            }
        }
        .multilineTextAlignment(.leading)
    }
}

/// The pass as a ticket stub: tap it to show the full-size code.
private struct PassCard: View {
    let me: UserProfile

    var body: some View {
        HStack(spacing: 12) {
            QRCodeView(content: QrPass.encode(me.uid) ?? "")
                .frame(width: 38, height: 38)
                .padding(3)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(.white))
            VStack(alignment: .leading, spacing: 1) {
                Text("Show my check-in pass").font(.subheadline.weight(.semibold))
                Text("One code for every event's check-in desk").font(.caption)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
        }
        .foregroundStyle(Palette.onPrimary)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .neuRaised(cornerRadius: Corner.large, fill: Palette.primary)
        .appear()
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

struct PassSheet: View {
    let me: UserProfile
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 2) {
                Text("CHECK-IN PASS").font(.caption.weight(.semibold)).foregroundStyle(Palette.onSurfaceVariant)
                Text(me.name).font(.title2.weight(.bold)).foregroundStyle(Palette.onSurface).lineLimit(1)
                RoleBadge(role: me.role)
            }
            QRCodeView(content: QrPass.encode(me.uid) ?? "", label: "Check-in QR code for \(me.name)")
                .frame(maxWidth: 260, maxHeight: 260)
                .padding(14)
                .background(RoundedRectangle(cornerRadius: Corner.large, style: .continuous).fill(.white))
            Text("Show this to a volunteer or organizer to check in.")
                .font(.subheadline)
                .foregroundStyle(Palette.onSurfaceVariant)
                .multilineTextAlignment(.center)
            Button { dismiss() } label: { Text("Done").frame(maxWidth: .infinity) }
                .buttonStyle(.primary)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppBackground())
        .modifier(MaxBrightness())
        .presentationDetents([.large])
    }
}

/// Organizers: everyone with an account, split by role.
private struct PeopleBreakdownCard: View {
    let users: [UserProfile]

    private func count(_ role: Role) -> Int { users.filter { $0.role == role }.count }

    var body: some View {
        AppCard(watermark: "person.fill", padding: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(users.count)").font(.title2.weight(.bold))
                    Text("people with an account").font(.subheadline).foregroundStyle(Palette.onSurfaceVariant)
                }
                BreakdownBar(parts: [
                    (label: "participant", count: count(.participant)),
                    (label: "judge", count: count(.judge)),
                    (label: "volunteer", count: count(.volunteer)),
                    (label: "organizer", count: count(.organizer)),
                ])
            }
        }
    }
}

/// Appearance and profile editing.
private struct SettingsSheet: View {
    let me: UserProfile
    let onSave: (_ name: String, _ organization: String) -> Void
    @Environment(\.dismiss) private var dismiss
    @AppStorage(ThemeMode.storageKey) private var themeMode = ThemeMode.auto
    @State private var name: String
    @State private var organization: String

    init(me: UserProfile, onSave: @escaping (_ name: String, _ organization: String) -> Void) {
        self.me = me
        self.onSave = onSave
        _name = State(initialValue: me.name)
        _organization = State(initialValue: me.organization)
    }

    private var changed: Bool {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        return !trimmedName.isEmpty && (trimmedName != me.name || organization.trimmingCharacters(in: .whitespaces) != me.organization)
    }

    var body: some View {
        NavigationStack {
            ScreenScroll(spacing: 12) {
                SectionHeader(title: "Appearance")
                Picker("Appearance", selection: $themeMode) {
                    ForEach(ThemeMode.allCases) { mode in Text(mode.label).tag(mode) }
                }
                .pickerStyle(.segmented)
                Text(themeMode.explanation).font(.footnote).foregroundStyle(Palette.onSurfaceVariant)
                SectionHeader(title: "Profile")
                TextField("Full name", text: $name).textContentType(.name).appField()
                TextField("School / company", text: $organization).textContentType(.organizationName).appField()
                Text("Only an organizer can change your role.").font(.footnote).foregroundStyle(Palette.onSurfaceVariant)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .appScreen()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(changed ? "Save" : "Done") {
                        if changed { onSave(name, organization) }
                        dismiss()
                    }
                }
            }
        }
        .preferredColorScheme(themeMode.colorScheme)
    }
}
