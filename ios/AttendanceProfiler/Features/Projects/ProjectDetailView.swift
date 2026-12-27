import SwiftUI
import AttendanceCore

/// Judges score the project here; organizers see every judge's scores and can remove the project.
struct ProjectDetailView: View {
    let eventId: String
    let projectId: String
    let me: UserProfile
    @StateObject private var project: Live<Project?>
    @StateObject private var scores: Live<[Score]>
    @StateObject private var users: Live<[UserProfile]>

    @Environment(\.dismiss) private var dismiss
    @State private var message: String?
    @State private var busy = false
    @State private var confirmDelete = false

    init(eventId: String, projectId: String, me: UserProfile) {
        self.eventId = eventId
        self.projectId = projectId
        self.me = me
        let repository = Services.shared.repository
        _project = StateObject(wrappedValue: repository.liveProject(eventId: eventId, projectId: projectId))
        // Organizers see every judge's score; judges only ever see their own.
        switch me.role {
        case .organizer:
            _scores = StateObject(wrappedValue: repository.liveAllScores())
            _users = StateObject(wrappedValue: repository.liveUsers())
        case .judge:
            _scores = StateObject(wrappedValue: repository.liveScores(by: me.uid))
            _users = StateObject(wrappedValue: Live<[UserProfile]>(constant: []))
        case .participant, .volunteer:
            _scores = StateObject(wrappedValue: Live<[Score]>(constant: []))
            _users = StateObject(wrappedValue: Live<[UserProfile]>(constant: []))
        }
    }

    private var repository: Repository { Services.shared.repository }
    private var organizer: Bool { me.role.canSeeEveryone }
    private var loaded: Bool { project.loaded && scores.loaded && users.loaded }

    private var current: Project? { project.present() }

    private var projectScores: [Score] {
        scores.or([]).filter { $0.eventId == eventId && $0.projectId == projectId }
    }

    private var judges: [UserProfile] {
        users.or([]).filter { $0.role == .judge }
    }

    private var judgeNames: [String: String] {
        var names: [String: String] = [:]
        for user in users.or([]) { names[user.uid] = user.name }
        return names
    }

    var body: some View {
        content
            .navigationTitle(current?.title ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .appScreen()
            .messageBanner($message)
            .toolbar {
                if organizer && current != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            confirmDelete = true
                        } label: {
                            Image(systemName: "trash")
                        }
                        .accessibilityLabel("Remove project")
                        .disabled(busy)
                    }
                }
            }
            .alert("Remove project?", isPresented: $confirmDelete) {
                Button("Remove", role: .destructive) { deleteProject() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The submission and all of its scores will be deleted.")
            }
    }

    @ViewBuilder
    private var content: some View {
        if !loaded {
            LoadingView()
        } else if let current {
            details(current)
        } else {
            ScreenScroll { ProjectNote(text: "This project was removed.") }
        }
    }

    private func details(_ project: Project) -> some View {
        ScreenScroll {
            ProjectInfoCard(project: project)
            if me.role.canJudge {
                judgeSection(project)
            }
            if organizer {
                AssignJudgesCard(project: project, judges: judges, busy: busy) { newJudges in
                    setJudges(newJudges)
                }
                AllScoresSection(scores: projectScores, judgeNames: judgeNames)
            }
        }
    }

    @ViewBuilder
    private func judgeSection(_ project: Project) -> some View {
        if project.assignedJudges.contains(me.uid) {
            let existing: Score? = projectScores.first { $0.judgeId == me.uid }
            ScoreForm(existing: existing, busy: busy) { values, comment in
                saveScore(values, comment)
            }
            // Start the form again from the saved score when it arrives or changes.
            .id(existing)
        } else {
            ProjectNote(text: "This project isn't assigned to you, so you can't score it.")
        }
    }

    // MARK: Actions

    private func run(_ success: String?, _ work: @escaping () async throws -> Void) {
        busy = true
        Task {
            do {
                try await work()
                if let success { message = success }
            } catch {
                message = userMessage(error)
            }
            busy = false
        }
    }

    private func saveScore(_ values: [Criterion: Int], _ comment: String) {
        let repository = self.repository
        let eventId = self.eventId
        let projectId = self.projectId
        let uid = me.uid
        run("Score saved") {
            try await repository.saveScore(eventId: eventId, projectId: projectId, judgeId: uid, values: values, comment: comment)
        }
    }

    private func setJudges(_ judges: [String]) {
        let repository = self.repository
        let eventId = self.eventId
        let projectId = self.projectId
        run(nil) {
            try await repository.setAssignedJudges(eventId: eventId, assignments: [projectId: judges])
        }
    }

    private func deleteProject() {
        guard let target = current else { return }
        let repository = self.repository
        busy = true
        Task {
            do {
                try await repository.deleteProject(target)
                busy = false
                dismiss()
            } catch {
                busy = false
                message = userMessage(error)
            }
        }
    }
}

// MARK: - Details

private struct ProjectInfoCard: View {
    let project: Project
    @Environment(\.openURL) private var openURL

    /// People often paste links without "https://"; add it so the link still opens.
    private var url: URL? {
        let link = project.link.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !link.isEmpty else { return nil }
        return URL(string: link.contains("://") ? link : "https://" + link)
    }

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 6) {
                Text(project.title).font(.title3.weight(.bold))
                IconLine(systemImage: "person.2.fill", text: "Team: \(project.teamLabel)", secondary: true)
                if !ProjectText.isBlank(project.description) {
                    Text(project.description).font(.subheadline)
                }
                if !ProjectText.isBlank(project.link) {
                    Button {
                        if let url { openURL(url) }
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Image(systemName: "link").font(.footnote)
                            Text(project.link).font(.subheadline).multilineTextAlignment(.leading)
                        }
                    }
                    .tint(Palette.primary)
                    .disabled(url == nil)
                }
            }
        }
    }
}

// MARK: - Scoring

private struct ScoreForm: View {
    let existing: Score?
    let busy: Bool
    let onSave: ([Criterion: Int], String) -> Void
    @State private var values: [Criterion: Int]
    @State private var comment: String

    private static let maxComment = 2000

    init(existing: Score?, busy: Bool, onSave: @escaping ([Criterion: Int], String) -> Void) {
        self.existing = existing
        self.busy = busy
        self.onSave = onSave
        var initial: [Criterion: Int] = [:]
        for criterion in Criterion.allCases { initial[criterion] = existing?.values[criterion] ?? 5 }
        _values = State(initialValue: initial)
        _comment = State(initialValue: existing?.comment ?? "")
    }

    private var total: Int { values.values.reduce(0, +) }
    private var commentTooLong: Bool { ProjectText.length(comment) > ScoreForm.maxComment }

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(existing == nil ? "Your score" : "Your score (saved)").font(.headline)
                Text("Other judges can't see your score. If results are published, the team sees your scores and notes without your name.")
                    .font(.caption)
                    .foregroundStyle(Palette.onSurfaceVariant)
                ForEach(Criterion.allCases, id: \.self) { criterion in
                    CriterionSlider(criterion: criterion, value: binding(criterion))
                }
                HStack {
                    Text("Total").font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(total) / \(Score.maxTotal)").font(.headline).contentTransition(.numericText())
                }
                TextField("Notes (optional)", text: $comment, axis: .vertical)
                    .lineLimit(2...6)
                    .appField()
                if commentTooLong {
                    Text("Notes can be at most \(ScoreForm.maxComment) characters.")
                        .font(.caption)
                        .foregroundStyle(Palette.error)
                }
                Button {
                    onSave(values, comment)
                } label: {
                    Text(existing == nil ? "Submit score" : "Update score").frame(maxWidth: .infinity)
                }
                .buttonStyle(.primary)
                .disabled(commentTooLong || busy)
            }
        }
    }

    private func binding(_ criterion: Criterion) -> Binding<Int> {
        Binding<Int>(
            get: { values[criterion] ?? 5 },
            set: { values[criterion] = $0 }
        )
    }
}

/// One criterion: its name, the chosen value, and a 1–10 slider.
private struct CriterionSlider: View {
    let criterion: Criterion
    @Binding var value: Int

    private var sliderValue: Binding<Double> {
        Binding<Double>(
            get: { Double(value) },
            set: { value = Int($0.rounded()) }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(criterion.label).font(.subheadline)
                Spacer()
                Text("\(value) / \(Score.max)").font(.subheadline.weight(.semibold))
            }
            Slider(value: sliderValue, in: Double(Score.min)...Double(Score.max), step: 1)
                .tint(Palette.primary)
                .accessibilityLabel(criterion.label)
                .accessibilityValue("\(value) out of \(Score.max)")
        }
    }
}

// MARK: - Organizer pieces

private struct AssignJudgesCard: View {
    let project: Project
    let judges: [UserProfile]
    let busy: Bool
    let onChange: ([String]) -> Void

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Judges").font(.headline)
                if judges.isEmpty {
                    Text("There are no judges yet. Give people the Judge role from the People tab.")
                        .font(.subheadline)
                        .foregroundStyle(Palette.onSurfaceVariant)
                } else {
                    Text("Tap to assign or unassign. Only assigned judges can see and score this project.")
                        .font(.caption)
                        .foregroundStyle(Palette.onSurfaceVariant)
                    FlowLayout(spacing: 8) {
                        ForEach(judges) { judge in
                            chip(judge)
                        }
                    }
                }
            }
        }
    }

    private func chip(_ judge: UserProfile) -> some View {
        let assigned = project.assignedJudges.contains(judge.uid)
        return Button {
            let updated: [String] = assigned
                ? project.assignedJudges.filter { $0 != judge.uid }
                : project.assignedJudges + [judge.uid]
            onChange(updated)
        } label: {
            JudgeChipLabel(name: judge.name, assigned: assigned)
        }
        .buttonStyle(.plain)
        .disabled(busy)
        .accessibilityLabel(judge.name)
        .accessibilityValue(assigned ? "Assigned" : "Not assigned")
    }
}

private struct JudgeChipLabel: View {
    let name: String
    let assigned: Bool

    var body: some View {
        if assigned {
            Pill(text: name, systemImage: "checkmark", container: Palette.primaryContainer, content: Palette.onPrimaryContainer)
        } else {
            Pill(text: name, outlined: true)
        }
    }
}

private struct AllScoresSection: View {
    let scores: [Score]
    let judgeNames: [String: String]

    private var sorted: [Score] { scores.sorted { $0.total > $1.total } }

    private var averageText: String {
        let totals = scores.map(\.total)
        let average = Double(totals.reduce(0, +)) / Double(max(totals.count, 1))
        return "Average: \(ProjectText.average(average)) / \(Score.maxTotal)"
    }

    var body: some View {
        SectionHeader(title: "Judges' scores")
        if scores.isEmpty {
            ProjectNote(text: "No judge has scored this project yet.")
        } else {
            Text(averageText).font(.subheadline).foregroundStyle(Palette.onSurfaceVariant)
            ForEach(sorted, id: \.judgeId) { score in
                ScoreCard(score: score, judgeName: judgeNames[score.judgeId] ?? "Judge")
            }
        }
    }
}

private struct ScoreCard: View {
    let score: Score
    let judgeName: String

    private var breakdown: String {
        Criterion.allCases
            .map { "\($0.label) \(score.values[$0] ?? 0)" }
            .joined(separator: " · ")
    }

    var body: some View {
        AppCard(padding: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(judgeName).font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(score.total) / \(Score.maxTotal)").font(.subheadline.weight(.semibold))
                }
                Text(breakdown).font(.caption).foregroundStyle(Palette.onSurfaceVariant)
                if !ProjectText.isBlank(score.comment) {
                    Text(score.comment).font(.subheadline)
                }
            }
        }
    }
}
