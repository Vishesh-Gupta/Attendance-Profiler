import Foundation

public struct RankedProject: Identifiable, Sendable {
    public var rank: Int
    public var project: Project
    /// Mean of judges' totals, or nil if nobody has scored it yet.
    public var averageTotal: Double?
    public var averageByCriterion: [Criterion: Double]
    public var judgeCount: Int
    public var id: String { project.eventId + "/" + project.id }
}

public struct JudgeProgress: Sendable {
    public var scored: Int
    public var total: Int
    public var remaining: Int { total - scored }
}

public enum Judging {
    private struct Key: Hashable { var eventId: String; var projectId: String }

    private static func average(_ values: [Int]) -> Double { Double(values.reduce(0, +)) / Double(values.count) }

    /// Ranks one event's projects by average total score. Unscored projects go last. Projects with
    /// the same average share a rank (1, 2, 2, 4).
    public static func leaderboard(projects: [Project], scores: [Score]) -> [RankedProject] {
        let byProject = Dictionary(grouping: scores) { Key(eventId: $0.eventId, projectId: $0.projectId) }
        var ranked = projects.map { project -> RankedProject in
            let projectScores = byProject[Key(eventId: project.eventId, projectId: project.id)] ?? []
            var byCriterion: [Criterion: Double] = [:]
            if !projectScores.isEmpty {
                for criterion in Criterion.allCases { byCriterion[criterion] = average(projectScores.map { $0.values[criterion] ?? 0 }) }
            }
            return RankedProject(
                rank: 0,
                project: project,
                averageTotal: projectScores.isEmpty ? nil : average(projectScores.map(\.total)),
                averageByCriterion: byCriterion,
                judgeCount: projectScores.count
            )
        }
        ranked.sort { a, b in
            let x = a.averageTotal ?? -Double.infinity
            let y = b.averageTotal ?? -Double.infinity
            return x != y ? x > y : a.project.title.lowercased() < b.project.title.lowercased()
        }
        var rank = 0
        for index in ranked.indices {
            let tied = index > 0 && ranked[index].averageTotal != nil && ranked[index].averageTotal == ranked[index - 1].averageTotal
            if !tied { rank = index + 1 }
            ranked[index].rank = rank
        }
        return ranked
    }

    /// The snapshot organizers publish as results.
    public static func resultEntries(_ leaderboard: [RankedProject]) -> [ResultEntry] {
        leaderboard.map {
            ResultEntry(
                projectId: $0.project.id,
                title: $0.project.title,
                members: $0.project.members.map(\.name),
                rank: $0.averageTotal == nil ? nil : $0.rank,
                average: $0.averageTotal,
                judgeCount: $0.judgeCount
            )
        }
    }

    /// Gives every project up to `judgesPerProject` judges, keeping existing assignments and handing
    /// new ones to whoever has the fewest projects so far. Returns only the projects whose judges change.
    public static func autoAssign(projects: [Project], judgeIds: [String], judgesPerProject: Int) -> [String: [String]] {
        var judges: [String] = []
        for id in judgeIds where !judges.contains(id) { judges.append(id) }
        guard !judges.isEmpty else { return [:] }
        let target = min(max(judgesPerProject, 1), judges.count)
        var load: [String: Int] = [:]
        for judge in judges { load[judge] = projects.filter { $0.assignedJudges.contains(judge) }.count }
        var changes: [String: [String]] = [:]
        for project in projects.sorted(by: { $0.id < $1.id }) {
            var current = project.assignedJudges.filter { load[$0] != nil }
            while current.count < target {
                // The first judge with the lowest load, as on Android.
                guard let next = judges.filter({ !current.contains($0) }).min(by: { load[$0]! < load[$1]! }) else { break }
                current.append(next)
                load[next]! += 1
            }
            if current != project.assignedJudges { changes[project.id] = current }
        }
        return changes
    }

    public static func progress(judgeId: String, projects: [Project], scores: [Score]) -> JudgeProgress {
        let keys = Set(projects.map { Key(eventId: $0.eventId, projectId: $0.id) })
        let scored = scores.filter { $0.judgeId == judgeId && keys.contains(Key(eventId: $0.eventId, projectId: $0.projectId)) }.count
        return JudgeProgress(scored: scored, total: projects.count)
    }
}
