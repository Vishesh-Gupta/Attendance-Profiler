import SwiftUI
import AttendanceCore

/// One event's projects: a to-do list for judges; judging and results management for organizers.
struct EventProjectsView: View {
    let eventId: String
    let me: UserProfile
    @StateObject private var event: Live<Event?>
    @StateObject private var results: Live<PublishedResults?>
    @StateObject private var projects: Live<[Project]>
    @StateObject private var scores: Live<[Score]>
    @StateObject private var users: Live<[UserProfile]>

    @State private var message: String?
    @State private var busy = false
    @State private var showAssign = false
    @State private var confirmPublish = false
    @State private var confirmUnpublish = false

    init(eventId: String, me: UserProfile) {
        self.eventId = eventId
        self.me = me
        let repository = Services.shared.repository
        _event = StateObject(wrappedValue: repository.liveEvent(eventId))
        _results = StateObject(wrappedValue: repository.liveResults(eventId: eventId))
        // Organizers read everything; judges only what is assigned to them and their own scores.
        switch me.role {
        case .organizer:
            _projects = StateObject(wrappedValue: repository.liveProjects(forEvent: eventId))
            _scores = StateObject(wrappedValue: repository.liveAllScores())
            _users = StateObject(wrappedValue: repository.liveUsers())
        case .judge:
            _projects = StateObject(wrappedValue: repository.liveAssignedProjects(judgeId: me.uid, eventId: eventId))
            _scores = StateObject(wrappedValue: repository.liveScores(by: me.uid))
            _users = StateObject(wrappedValue: Live<[UserProfile]>(constant: []))
        case .participant, .volunteer:
            _projects = StateObject(wrappedValue: Live<[Project]>(constant: []))
            _scores = StateObject(wrappedValue: Live<[Score]>(constant: []))
            _users = StateObject(wrappedValue: Live<[UserProfile]>(constant: []))
        }
    }

    private var repository: Repository { Services.shared.repository }
    private var organizer: Bool { me.role.canSeeEveryone }

    private var loaded: Bool {
        event.loaded && results.loaded && projects.loaded && scores.loaded && users.loaded
    }

    private var sortedProjects: [Project] {
        projects.or([]).sorted { $0.title.lowercased() < $1.title.lowercased() }
    }

    private var eventScores: [Score] {
        scores.or([]).filter { $0.eventId == eventId }
    }

    private var leaderboard: [RankedProject] {
        Judging.leaderboard(projects: projects.or([]), scores: eventScores)
    }

    private var judges: [UserProfile] {
        users.or([]).filter { $0.role == .judge }
    }

    private var published: Bool {
        let current: PublishedResults? = results.present()
        return current != nil
    }

    private var title: String {
        let current: Event? = event.present()
        return current.map { "\($0.name) projects" } ?? ""
    }

    var body: some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .appScreen()
            .messageBanner($message)
            .sheet(isPresented: $showAssign) {
                AutoAssignSheet(judgeCount: judges.count) { perProject in
                    assign(perProject)
                }
            }
            .alert(published ? "Update published results?" : "Publish results?", isPresented: $confirmPublish) {
                Button("Publish") { publish() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(publishWarning)
            }
            .alert("Unpublish results?", isPresented: $confirmUnpublish) {
                Button("Unpublish", role: .destructive) { unpublish() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Participants will no longer see the rankings, and teams will no longer see their scores or judges' notes.")
            }
    }

    @ViewBuilder
    private var content: some View {
        if !loaded {
            LoadingView()
        } else if organizer {
            organizerContent
        } else {
            JudgeEventProjects(me: me, projects: sortedProjects, scores: eventScores)
        }
    }

    private var organizerContent: some View {
        let ranked = leaderboard
        let all = projects.or([])
        return ScreenScroll {
            OrganizerJudgingCard(
                judgeCount: judges.count,
                projectCount: all.count,
                unassigned: all.filter { $0.assignedJudges.isEmpty }.count,
                busy: busy,
                onAssign: { showAssign = true }
            )
            OrganizerResultsCard(
                eventId: eventId,
                published: published,
                hasProjects: !all.isEmpty,
                busy: busy,
                onPublish: { confirmPublish = true },
                onUnpublish: { confirmUnpublish = true }
            )
            SectionHeader(title: "Leaderboard")
            Text("Ranked by average total across judges (out of \(Score.maxTotal)).")
                .font(.caption)
                .foregroundStyle(Palette.onSurfaceVariant)
            if ranked.isEmpty {
                ProjectNote(text: "No projects have been submitted yet.")
            }
            ForEach(ranked) { entry in
                NavigationLink(value: Route.project(eventId: eventId, projectId: entry.project.id)) {
                    LeaderboardRow(entry: entry)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var publishWarning: String {
        let unscored = leaderboard.filter { $0.averageTotal == nil }.count
        var text = "Everyone will see the current leaderboard. Each team will also see its own scores and judges' notes, without judges' names."
        if unscored > 0 {
            text += "\n\n\(ProjectText.count(unscored, "project")) \(unscored == 1 ? "hasn't" : "haven't") been scored yet."
        }
        return text
    }

    // MARK: Actions

    private func run(_ success: String, _ work: @escaping () async throws -> Void) {
        busy = true
        Task {
            do {
                try await work()
                message = success
            } catch {
                message = userMessage(error)
            }
            busy = false
        }
    }

    private func assign(_ perProject: Int) {
        let changes = Judging.autoAssign(projects: projects.or([]), judgeIds: judges.map(\.uid), judgesPerProject: perProject)
        let repository = self.repository
        let eventId = self.eventId
        let success = changes.isEmpty
            ? "Every project already has judges"
            : "Assigned judges to \(ProjectText.count(changes.count, "project"))"
        run(success) {
            try await repository.setAssignedJudges(eventId: eventId, assignments: changes)
        }
    }

    private func publish() {
        let entries = Judging.resultEntries(leaderboard)
        let repository = self.repository
        let eventId = self.eventId
        let uid = me.uid
        run(published ? "Published results updated" : "Results published") {
            try await repository.publishResults(eventId: eventId, entries: entries, publishedBy: uid)
        }
    }

    private func unpublish() {
        let repository = self.repository
        let eventId = self.eventId
        run("Results hidden") {
            try await repository.unpublishResults(eventId: eventId)
        }
    }
}

// MARK: - Organizer pieces

private struct OrganizerJudgingCard: View {
    let judgeCount: Int
    let projectCount: Int
    let unassigned: Int
    let busy: Bool
    let onAssign: () -> Void

    private var status: String {
        if judgeCount == 0 { return "There are no judges yet. Give people the Judge role from the People tab." }
        if unassigned > 0 {
            return "\(unassigned) of \(ProjectText.count(projectCount, "project")) \(unassigned == 1 ? "has" : "have") no judges."
        }
        return "Every project has judges. \(ProjectText.count(judgeCount, "judge")) available."
    }

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Judging").font(.headline)
                Text(status).font(.subheadline).foregroundStyle(Palette.onSurfaceVariant)
                Button("Auto-assign judges", action: onAssign)
                    .buttonStyle(.outline)
                    .disabled(judgeCount == 0 || projectCount == 0 || busy)
            }
        }
    }
}

private struct OrganizerResultsCard: View {
    let eventId: String
    let published: Bool
    let hasProjects: Bool
    let busy: Bool
    let onPublish: () -> Void
    let onUnpublish: () -> Void

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Results").font(.headline)
                    Spacer()
                    if published {
                        Pill(text: "Published", systemImage: "checkmark", container: Palette.successContainer, content: Palette.onSuccessContainer)
                    } else {
                        Pill(text: "Not published", outlined: true)
                    }
                }
                Text(published
                     ? "Published. Everyone can see the rankings, and teams can see their own scores and judges' notes."
                     : "Not published. Participants can't see rankings or scores yet.")
                    .font(.subheadline)
                    .foregroundStyle(Palette.onSurfaceVariant)
                actions
            }
        }
    }

    @ViewBuilder
    private var actions: some View {
        if published {
            HStack(spacing: 8) {
                NavigationLink(value: Route.results(eventId: eventId)) { Text("View") }
                    .buttonStyle(.outline)
                Button("Update", action: onPublish)
                    .buttonStyle(.outline)
                    .disabled(busy)
                Button("Unpublish", action: onUnpublish)
                    .font(.subheadline.weight(.medium))
                    .tint(Palette.error)
                    .padding(.horizontal, 8)
                    .disabled(busy)
            }
        } else {
            Button("Publish results", action: onPublish)
                .buttonStyle(.primary)
                .disabled(!hasProjects || busy)
        }
    }
}

/// One project on the organizer's leaderboard: rank, title, team, how many judges scored, average.
private struct LeaderboardRow: View {
    let entry: RankedProject

    private var unassigned: Bool { entry.project.assignedJudges.isEmpty }

    private var rankText: String {
        entry.averageTotal == nil ? "–" : "#\(entry.rank)"
    }

    private var judgesText: String {
        unassigned ? "no judges assigned" : "\(entry.judgeCount)/\(entry.project.assignedJudges.count) judges scored"
    }

    private var averageText: String {
        entry.averageTotal.map { ProjectText.average($0) } ?? "Unscored"
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(rankText)
                .font(.title3.weight(.bold))
                .foregroundStyle(Palette.onSurface)
                .frame(width: 40, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.project.title).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.onSurface)
                if !entry.project.teamLabel.isEmpty {
                    Text(entry.project.teamLabel).font(.caption).foregroundStyle(Palette.onSurfaceVariant)
                }
                Text(judgesText).font(.caption).foregroundStyle(unassigned ? Palette.error : Palette.onSurfaceVariant)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .multilineTextAlignment(.leading)
            Text(averageText)
                .font(entry.averageTotal == nil ? Font.caption.weight(.medium) : Font.headline)
                .foregroundStyle(entry.averageTotal == nil ? Palette.onSurfaceVariant : Palette.onSurface)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .neuRaised(cornerRadius: Corner.medium, elevation: 4)
        .appear()
        .accessibilityElement(children: .combine)
    }
}

/// Asks how many judges each project should have.
private struct AutoAssignSheet: View {
    let judgeCount: Int
    let onAssign: (Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var perProject: Int

    init(judgeCount: Int, onAssign: @escaping (Int) -> Void) {
        self.judgeCount = judgeCount
        self.onAssign = onAssign
        _perProject = State(initialValue: max(1, min(2, judgeCount)))
    }

    var body: some View {
        NavigationStack {
            ScreenScroll {
                AppCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Stepper("Judges per project: \(perProject)", value: $perProject, in: 1...max(1, judgeCount))
                            .font(.subheadline.weight(.semibold))
                        Text("Existing assignments are kept. New ones go to the judges with the fewest projects.")
                            .font(.caption)
                            .foregroundStyle(Palette.onSurfaceVariant)
                    }
                }
            }
            .navigationTitle("Auto-assign judges")
            .navigationBarTitleDisplayMode(.inline)
            .appScreen()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Assign") {
                        dismiss()
                        onAssign(perProject)
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - Judges

/// A judge's assigned projects for this event, with their progress.
private struct JudgeEventProjects: View {
    let me: UserProfile
    let projects: [Project]
    /// The judge's own scores for this event.
    let scores: [Score]

    private var myScores: [String: Score] {
        var result: [String: Score] = [:]
        for score in scores where score.judgeId == me.uid { result[score.projectId] = score }
        return result
    }

    var body: some View {
        let myScores = self.myScores
        ScreenScroll {
            if projects.isEmpty {
                EmptyState(
                    systemImage: "star.fill",
                    title: "Nothing to judge yet",
                    message: "No projects have been assigned to you yet. Organizers assign judges once teams submit."
                )
            } else {
                SectionHeader(title: "Projects assigned to you")
                JudgeProgressLine(progress: Judging.progress(judgeId: me.uid, projects: projects, scores: scores))
                ForEach(projects) { project in
                    JudgeProjectRow(project: project, myScore: myScores[project.id])
                }
            }
        }
    }
}
