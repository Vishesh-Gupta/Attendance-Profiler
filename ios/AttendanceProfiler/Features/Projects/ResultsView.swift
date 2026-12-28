import SwiftUI
import AttendanceCore

/// Published results for an event, visible to everyone once an organizer publishes them.
struct ResultsView: View {
    let eventId: String
    let me: UserProfile

    @StateObject private var event: Live<Event?>
    @StateObject private var results: Live<PublishedResults?>
    @StateObject private var team: Live<Project?>

    init(eventId: String, me: UserProfile) {
        self.eventId = eventId
        self.me = me
        let repository = Services.shared.repository
        _event = StateObject(wrappedValue: repository.liveEvent(eventId))
        _results = StateObject(wrappedValue: repository.liveResults(eventId: eventId))
        _team = StateObject(wrappedValue: repository.liveTeam(eventId: eventId, uid: me.uid))
    }

    private var title: String {
        guard let name = event.present()?.name else { return "" }
        return "\(name) results"
    }

    var body: some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .appScreen()
    }

    @ViewBuilder
    private var content: some View {
        if !(event.loaded && results.loaded && team.loaded) {
            LoadingView()
        } else if let published: PublishedResults = results.present() {
            leaderboard(published, myTeam: team.present())
        } else {
            EmptyState(systemImage: "trophy.fill", title: "No results yet", message: "Results haven't been published yet.")
        }
    }

    private func leaderboard(_ published: PublishedResults, myTeam: Project?) -> some View {
        ScreenScroll(spacing: 8) {
            Text("Published \(published.publishedAt.formatted(date: .abbreviated, time: .shortened)). Scores are averages of judges' totals out of \(Score.maxTotal).")
                .font(.caption)
                .foregroundStyle(Palette.onSurfaceVariant)
            if let myTeam {
                // Scores are only readable once results are published, so this card (and its
                // listener) exists only then, and starts again if the person changes team.
                MyTeamScoresCard(team: myTeam).id(myTeam.id)
            }
            ForEach(published.entries) { (entry: ResultEntry) in
                ResultRow(entry: entry, mine: entry.projectId == myTeam?.id)
            }
        }
    }
}

private func oneDecimal(_ value: Double) -> String {
    String(format: "%.1f", locale: Locale.current, value)
}

/// One line of the leaderboard: rank, team and average.
private struct ResultRow: View {
    let entry: ResultEntry
    let mine: Bool

    private var rankText: String {
        guard let rank = entry.rank else { return "–" }
        return "#\(rank)"
    }

    private var averageText: String {
        guard let average = entry.average else { return "Unscored" }
        return oneDecimal(average)
    }

    var body: some View {
        ListRow(
            title: mine ? "\(entry.title) (your team)" : entry.title,
            detail: entry.members.joined(separator: ", "),
            highlighted: mine,
            leading: {
                Text(rankText)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Palette.onSurface)
                    .frame(width: 40, alignment: .leading)
            },
            trailing: {
                Text(averageText)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.onSurface)
            }
        )
        .accessibilityElement(children: .combine)
    }
}

/// The signed-in person's team's scores. Judges are anonymous: "Judge 1", "Judge 2".
private struct MyTeamScoresCard: View {
    let team: Project
    @StateObject private var scores: Live<[Score]>

    init(team: Project) {
        self.team = team
        _scores = StateObject(wrappedValue: Services.shared.repository.liveScores(eventId: team.eventId, projectId: team.id))
    }

    var body: some View {
        AppCard(fill: Palette.secondaryContainer, foreground: Palette.onSecondaryContainer) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Your team's scores: \(team.title)").font(.subheadline.weight(.semibold))
                breakdown
            }
        }
    }

    @ViewBuilder
    private var breakdown: some View {
        if let list = scores.value {
            if list.isEmpty {
                Text("No judge scored your project.").font(.footnote)
            } else {
                criteria(list)
                judges(list)
            }
        } else {
            ProgressView()
        }
    }

    private func average(_ criterion: Criterion, _ list: [Score]) -> Double {
        let sum = list.reduce(0) { (total: Int, score: Score) -> Int in total + (score.values[criterion] ?? 0) }
        return Double(sum) / Double(list.count)
    }

    private func criteria(_ list: [Score]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Criterion.allCases, id: \.self) { (criterion: Criterion) in
                Text("\(criterion.label): \(oneDecimal(average(criterion, list))) / \(Score.max)")
                    .font(.footnote)
            }
        }
    }

    private func judges(_ list: [Score]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(list.enumerated()), id: \.offset) { index, score in
                Text("Judge \(index + 1): \(score.total) / \(Score.maxTotal)")
                    .font(.footnote.weight(.semibold))
                    .padding(.top, 4)
                if !score.comment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("“\(score.comment)”").font(.footnote)
                }
            }
        }
    }
}
