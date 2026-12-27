import SwiftUI
import AttendanceCore

/// The Projects tab. Participants see their teams' projects; judges see what they've been assigned;
/// organizers pick an event to manage judging and results.
struct ProjectsView: View {
    let me: UserProfile
    @StateObject private var events: Live<[Event]>
    @StateObject private var projects: Live<[Project]>
    @StateObject private var myScores: Live<[Score]>

    init(me: UserProfile) {
        self.me = me
        let repository = Services.shared.repository
        _events = StateObject(wrappedValue: repository.liveEvents())
        // Each role may only read its own slice of projects and scores.
        switch me.role {
        case .judge:
            _projects = StateObject(wrappedValue: repository.liveAssignedProjects(judgeId: me.uid))
            _myScores = StateObject(wrappedValue: repository.liveScores(by: me.uid))
        case .organizer:
            _projects = StateObject(wrappedValue: repository.liveAllProjects())
            _myScores = StateObject(wrappedValue: Live<[Score]>(constant: []))
        case .participant:
            _projects = StateObject(wrappedValue: repository.liveProjects(of: me.uid))
            _myScores = StateObject(wrappedValue: Live<[Score]>(constant: []))
        case .volunteer:
            _projects = StateObject(wrappedValue: Live<[Project]>(constant: []))
            _myScores = StateObject(wrappedValue: Live<[Score]>(constant: []))
        }
    }

    private var title: String {
        switch me.role {
        case .judge: return "Judging"
        case .organizer: return "Projects"
        case .participant, .volunteer: return "My projects"
        }
    }

    var body: some View {
        content
            .navigationTitle(title)
            .appScreen()
    }

    @ViewBuilder
    private var content: some View {
        if let events = events.value, let projects = projects.value, let scores = myScores.value {
            switch me.role {
            case .judge:
                JudgingList(me: me, events: events, projects: projects, scores: scores)
            case .organizer:
                OrganizerEventList(events: events, projects: projects)
            case .participant, .volunteer:
                MyProjectsList(events: events, projects: projects)
            }
        } else {
            LoadingView()
        }
    }
}

// MARK: - Participants

private struct MyProject: Identifiable {
    let event: Event
    let project: Project
    var id: String { event.id + "/" + project.id }
}

private struct MyProjectsList: View {
    let events: [Event]
    let projects: [Project]

    private var rows: [MyProject] {
        var eventsById: [String: Event] = [:]
        for event in events { eventsById[event.id] = event }
        let rows: [MyProject] = projects.compactMap { project in
            guard let event = eventsById[project.eventId] else { return nil }
            return MyProject(event: event, project: project)
        }
        return rows.sorted { $0.event.startEpochDay > $1.event.startEpochDay }
    }

    var body: some View {
        let rows = self.rows
        ScreenScroll {
            if rows.isEmpty {
                EmptyState(
                    systemImage: "person.3.fill",
                    title: "No teams yet",
                    message: "You're not on any teams yet. Once you're confirmed for an event, create or join a team from its page."
                )
            } else {
                ForEach(rows) { row in
                    NavigationLink(value: Route.team(eventId: row.event.id)) {
                        ListRow(
                            title: row.project.title,
                            detail: "\(row.event.name) · \(row.project.teamLabel)",
                            leading: { DateTile(epochDay: row.event.startEpochDay, accentKey: row.event.id) },
                            trailing: { Image(systemName: "chevron.right") }
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - Judges

private struct JudgeGroup: Identifiable {
    let event: Event
    let projects: [Project]
    var id: String { event.id }
}

private struct JudgingList: View {
    let me: UserProfile
    let events: [Event]
    let projects: [Project]
    let scores: [Score]

    private var groups: [JudgeGroup] {
        let byEvent = Dictionary(grouping: projects) { $0.eventId }
        return events.compactMap { event -> JudgeGroup? in
            guard let list = byEvent[event.id], !list.isEmpty else { return nil }
            return JudgeGroup(event: event, projects: list.sorted { $0.title.lowercased() < $1.title.lowercased() })
        }
    }

    var body: some View {
        let groups = self.groups
        ScreenScroll {
            if groups.isEmpty {
                EmptyState(
                    systemImage: "star.fill",
                    title: "Nothing to judge yet",
                    message: "No projects have been assigned to you yet. Organizers assign judges once teams submit."
                )
            } else {
                ForEach(groups) { group in
                    JudgeGroupSection(me: me, group: group, scores: scores)
                }
            }
        }
    }
}

/// One event's assigned projects with the judge's progress through them.
private struct JudgeGroupSection: View {
    let me: UserProfile
    let group: JudgeGroup
    let scores: [Score]

    private var myScores: [String: Score] {
        var result: [String: Score] = [:]
        for score in scores where score.eventId == group.event.id && score.judgeId == me.uid {
            result[score.projectId] = score
        }
        return result
    }

    private var summary: String {
        "\(Format.eventDates(group.event)) · \(ProjectText.count(group.projects.count, "project")) assigned to you"
    }

    var body: some View {
        let myScores = self.myScores
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(group.event.name).font(.headline).foregroundStyle(Palette.onSurface)
                Text(summary).font(.caption).foregroundStyle(Palette.onSurfaceVariant)
            }
            .padding(.top, 4)
            JudgeProgressLine(progress: Judging.progress(judgeId: me.uid, projects: group.projects, scores: scores))
            ForEach(group.projects) { project in
                JudgeProjectRow(project: project, myScore: myScores[project.id])
            }
        }
    }
}

// MARK: - Organizers

private struct EventCount: Identifiable {
    let event: Event
    let count: Int
    var id: String { event.id }
}

private struct OrganizerEventList: View {
    let events: [Event]
    let projects: [Project]

    private var rows: [EventCount] {
        let byEvent = Dictionary(grouping: projects) { $0.eventId }
        return events.compactMap { event -> EventCount? in
            guard let list = byEvent[event.id], !list.isEmpty else { return nil }
            return EventCount(event: event, count: list.count)
        }
    }

    var body: some View {
        let rows = self.rows
        ScreenScroll {
            if rows.isEmpty {
                EmptyState(
                    systemImage: "star.fill",
                    title: "No projects yet",
                    message: "No projects have been submitted yet."
                )
            } else {
                ForEach(rows) { row in
                    NavigationLink(value: Route.eventProjects(eventId: row.event.id)) {
                        ListRow(
                            title: row.event.name,
                            detail: "\(Format.eventDates(row.event)) · \(ProjectText.count(row.count, "project"))",
                            leading: { DateTile(epochDay: row.event.startEpochDay, accentKey: row.event.id) },
                            trailing: { Image(systemName: "chevron.right") }
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
