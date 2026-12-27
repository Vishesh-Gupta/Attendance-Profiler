import SwiftUI
import AttendanceCore

// Pieces shared by the Projects screens.

enum ProjectText {
    /// "1 project", "3 projects".
    static func count(_ count: Int, _ noun: String) -> String { "\(count) \(noun)\(count == 1 ? "" : "s")" }

    /// An average score to one decimal place.
    static func average(_ value: Double) -> String { String(format: "%.1f", value) }

    /// How many characters the backend counts, which is what its length limits are written in.
    static func length(_ text: String) -> Int { text.utf16.count }

    static func isBlank(_ text: String) -> Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

/// How far a judge has got through their projects: a bar with a line of text underneath.
struct JudgeProgressLine: View {
    let progress: JudgeProgress

    private var fraction: Double {
        progress.total == 0 ? 0 : Double(progress.scored) / Double(progress.total)
    }

    private var label: String {
        progress.remaining == 0 ? "All \(progress.total) scored" : "\(progress.scored) of \(progress.total) scored"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            ProgressView(value: fraction).tint(Palette.primary)
            Text(label).font(.caption.weight(.medium)).foregroundStyle(Palette.onSurfaceVariant)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}

/// One project in a judge's list, showing whether they have scored it. Opens the project.
struct JudgeProjectRow: View {
    let project: Project
    let myScore: Score?

    var body: some View {
        NavigationLink(value: Route.project(eventId: project.eventId, projectId: project.id)) {
            ListRow(title: project.title, detail: project.teamLabel, trailing: { JudgeScoreState(myScore: myScore) })
        }
        .buttonStyle(.plain)
    }
}

private struct JudgeScoreState: View {
    let myScore: Score?

    var body: some View {
        if let myScore {
            HStack(spacing: 4) {
                Image(systemName: "checkmark").foregroundStyle(Palette.primary)
                Text("\(myScore.total)/\(Score.maxTotal)")
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Scored \(myScore.total) out of \(Score.maxTotal)")
        } else {
            Text("To score").foregroundStyle(Palette.tertiary)
        }
    }
}

/// A short explanation in a card, for states where there is nothing else to show.
struct ProjectNote: View {
    let text: String
    var isError = false

    var body: some View {
        AppCard {
            Text(text)
                .font(.subheadline)
                .foregroundStyle(isError ? Palette.error : Palette.onSurface)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
