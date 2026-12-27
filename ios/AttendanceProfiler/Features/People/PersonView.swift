import SwiftUI
import AttendanceCore

private struct PersonProject: Identifiable {
    let event: Event
    let project: Project
    var id: String { event.id + "/" + project.id }
}

/// Organizers only: a person's attendance, projects and role.
struct PersonView: View {
    let uid: String
    let me: UserProfile

    @StateObject private var person: Live<UserProfile?>
    @StateObject private var eventList: Live<[Event]>
    @StateObject private var checkInList: Live<[CheckIn]>
    @StateObject private var registrationList: Live<[Registration]>
    @StateObject private var projectList: Live<[Project]>

    @State private var message: String?
    @State private var busy = false

    private let repository = Services.shared.repository

    init(uid: String, me: UserProfile) {
        self.uid = uid
        self.me = me
        let repository = Services.shared.repository
        _person = StateObject(wrappedValue: repository.liveUser(uid))
        _eventList = StateObject(wrappedValue: repository.liveEvents())
        _checkInList = StateObject(wrappedValue: repository.liveCheckIns(of: uid))
        _registrationList = StateObject(wrappedValue: repository.liveRegistrations(of: uid))
        _projectList = StateObject(wrappedValue: repository.liveProjects(of: uid))
    }

    private var loaded: Bool {
        person.loaded && eventList.loaded && checkInList.loaded && registrationList.loaded
    }

    private var profile: AttendanceProfile {
        Profiler.profile(
            userId: uid,
            allEvents: eventList.or([]),
            checkIns: checkInList.or([]),
            registrations: registrationList.or([]),
            today: EpochDay.today()
        )
    }

    /// Their projects with the event each belongs to, newest event first.
    private var projects: [PersonProject] {
        var byId: [String: Event] = [:]
        for event in eventList.or([]) { byId[event.id] = event }
        let paired: [PersonProject] = projectList.or([]).compactMap { project -> PersonProject? in
            guard let event = byId[project.eventId] else { return nil }
            return PersonProject(event: event, project: project)
        }
        return paired.sorted { $0.event.startEpochDay > $1.event.startEpochDay }
    }

    var body: some View {
        content
            .navigationTitle(person.present()?.name ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .messageBanner($message)
            .appScreen()
    }

    @ViewBuilder
    private var content: some View {
        if !loaded {
            LoadingView()
        } else if let user: UserProfile = person.present() {
            details(user, profile)
        } else {
            // The account was deleted while this screen was open.
            EmptyState(systemImage: "person.fill.questionmark", title: "Person not found", message: "This account no longer exists.")
        }
    }

    private func details(_ user: UserProfile, _ profile: AttendanceProfile) -> some View {
        ScreenScroll {
            PersonHeaderCard(
                user: user,
                tier: profile.tier,
                canChangeRole: me.role.canManageEvents && me.uid != user.uid,
                busy: busy,
                onPickRole: { (role: Role) in setRole(role, for: user) }
            )
            ProfileStatsCard(profile: profile)
            projectsSection
            SectionHeader(title: "History")
            if profile.timeline.isEmpty {
                Text("No past events yet.")
                    .font(.subheadline)
                    .foregroundStyle(Palette.onSurfaceVariant)
            }
            ForEach(profile.timeline) { (entry: TimelineEntry) in
                NavigationLink(value: Route.event(entry.event.id)) {
                    TimelineRow(entry: entry)
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var projectsSection: some View {
        let items = projects
        if !items.isEmpty {
            SectionHeader(title: "Projects")
            ForEach(items) { (item: PersonProject) in
                NavigationLink(value: Route.project(eventId: item.event.id, projectId: item.project.id)) {
                    ListRow(title: item.project.title, detail: "\(item.event.name) · \(item.project.teamLabel)", trailing: {
                        Image(systemName: "chevron.right").accessibilityHidden(true)
                    })
                }
                .buttonStyle(.plain)
            }
        }
    }

    @MainActor
    private func setRole(_ role: Role, for user: UserProfile) {
        guard role != user.role, !busy else { return }
        busy = true
        Task { @MainActor in
            do {
                try await repository.setRole(uid: user.uid, role: role)
                message = "\(user.name) is now a \(role.label.lowercased())"
            } catch {
                message = userMessage(error)
            }
            busy = false
        }
    }
}

/// Who the person is, and for organizers looking at someone else, the chips that change their role.
private struct PersonHeaderCard: View {
    let user: UserProfile
    let tier: AttendanceTier
    let canChangeRole: Bool
    let busy: Bool
    let onPickRole: (Role) -> Void

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 10) {
                identity
                if canChangeRole { roleChooser }
            }
        }
    }

    private var identity: some View {
        HStack(alignment: .top, spacing: 12) {
            Avatar(name: user.name, size: 48)
            VStack(alignment: .leading, spacing: 3) {
                Text(user.email)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.onSurface)
                if !user.organization.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(user.organization)
                        .font(.footnote)
                        .foregroundStyle(Palette.onSurfaceVariant)
                }
                FlowLayout(spacing: 6) {
                    RoleBadge(role: user.role)
                    TierBadge(tier: tier)
                }
                .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var roleChooser: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Change role")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Palette.onSurface)
            FlowLayout(spacing: 8) {
                ForEach(Role.allCases, id: \.self) { (role: Role) in
                    PeopleChip(label: role.label, selected: user.role == role) { onPickRole(role) }
                }
            }
            .disabled(busy)
            .opacity(busy ? 0.6 : 1)
        }
    }
}
