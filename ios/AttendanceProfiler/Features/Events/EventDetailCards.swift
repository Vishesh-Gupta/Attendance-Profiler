import SwiftUI
import AttendanceCore

// The cards at the top of the event screen: what the event is and where the viewer stands with it.

/// The event's name over its cover art, with dates, place and the team deadline underneath.
struct EventHero: View {
    let event: Event
    let today: Int

    private var deadlineLine: String {
        (event.teamsOpen(today) ? "Teams lock and withdrawals close on " : "Teams locked on ")
            + Format.day(event.teamDeadlineEpochDay) + "."
    }

    var body: some View {
        HeroCard(accentKey: event.id, coverHeight: 84) {
            VStack(alignment: .leading, spacing: 4) {
                Pill(text: Format.countdown(event, today: today), container: Palette.neuSurface, content: Palette.onSurface)
                Spacer(minLength: 0)
                Text(event.name).font(.title3.weight(.bold)).lineLimit(2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } content: {
            IconLine(systemImage: "calendar", text: Format.eventDates(event))
            if !event.location.isEmpty {
                IconLine(systemImage: "mappin.and.ellipse", text: event.location)
            }
            if !event.isOver(today) {
                IconLine(systemImage: "lock.fill", text: deadlineLine, secondary: true)
            }
        }
    }
}

/// Three lines to start with; tap for the rest.
struct EventDescription: View {
    let text: String
    @State private var expanded = false
    @State private var clippedHeight: CGFloat = 0
    @State private var fullHeight: CGFloat = 0

    /// True when three lines aren't enough to show everything.
    private var clipped: Bool { fullHeight > clippedHeight + 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Palette.onSurfaceVariant)
                .lineLimit(expanded ? nil : 3)
                .frame(maxWidth: .infinity, alignment: .leading)
                // Two invisible copies measure the text at three lines and in full.
                .background(alignment: .top) {
                    Text(text).font(.subheadline).lineLimit(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(HeightReader(height: $clippedHeight))
                        .hidden()
                }
                .background(alignment: .top) {
                    Text(text).font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(HeightReader(height: $fullHeight))
                        .hidden()
                }
            if clipped || expanded {
                Text(expanded ? "Show less" : "Read more")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.primary)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if clipped || expanded { withAnimation(.easeInOut(duration: 0.2)) { expanded.toggle() } }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(clipped || expanded ? .isButton : [])
    }
}

private struct HeightReader: View {
    @Binding var height: CGFloat

    var body: some View {
        GeometryReader { proxy in
            Color.clear
                .onAppear { height = proxy.size.height }
                .onChange(of: proxy.size.height) { _, newValue in height = newValue }
        }
    }
}

/// The viewer's application: apply, see the decision, resend the confirmation email, or withdraw.
struct EventMyStatusCard: View {
    let status: RegistrationStatus?
    let email: String
    let checkedIn: Bool
    let upcoming: Bool
    let canWithdraw: Bool
    let onTeam: Bool
    let busy: Bool
    let onSetRegistered: (Bool) -> Void
    let onResendEmail: () -> Void
    @State private var confirmWithdraw = false

    /// The card's colour says where you stand before you read a word of it.
    private var colors: (fill: Color, content: Color) {
        if checkedIn || (upcoming && status == .confirmed) { return (Palette.successContainer, Palette.onSuccessContainer) }
        if upcoming && status == .approved { return (Palette.warningContainer, Palette.onWarningContainer) }
        if upcoming && status == .declined { return (Palette.errorContainer, Palette.onErrorContainer) }
        if upcoming && status == nil { return (Palette.primaryContainer, Palette.onPrimaryContainer) }
        return (Palette.neuSurface, Palette.onSurface)
    }

    var body: some View {
        AppCard(fill: colors.fill, foreground: colors.content, watermark: checkedIn || status == .confirmed ? "checkmark" : "envelope.fill") {
            VStack(alignment: .leading, spacing: 6) {
                lines
            }
        }
        .alert("Withdraw application?", isPresented: $confirmWithdraw) {
            Button("Withdraw", role: .destructive) { onSetRegistered(false) }
            Button("Keep", role: .cancel) {}
        } message: {
            Text("If you apply again, you'll go back to the review queue." + (onTeam ? " You'll also be removed from your team." : ""))
        }
    }

    @ViewBuilder
    private var lines: some View {
        if checkedIn {
            Text("You're checked in.").font(.headline)
        } else if !upcoming {
            Text(status == .confirmed ? "You confirmed but weren't checked in." : "You didn't attend this event.")
                .font(.subheadline)
        } else if let status {
            applied(status)
        } else {
            Text("Want to come?").font(.headline)
            Text("Apply, and organizers will email you once they've reviewed your application.").font(.subheadline)
            Button("Apply to attend") { onSetRegistered(true) }
                .buttonStyle(.primary)
                .disabled(busy)
        }
    }

    @ViewBuilder
    private func applied(_ status: RegistrationStatus) -> some View {
        let accepted = status == .approved || status == .confirmed
        Text(title(status)).font(.headline)
        Text(explanation(status)).font(.subheadline)
        if status == .approved {
            Button("Resend confirmation email") { onResendEmail() }
                .buttonStyle(.primary)
                .disabled(busy)
        }
        if status == .declined {
            EmptyView()
        } else if accepted && !canWithdraw {
            Text("It's less than \(Event.teamLockDays) days before the event, so you can no longer withdraw. Contact the organizers if something comes up.")
                .font(.caption)
        } else {
            Button(status == .confirmed ? "I can't make it" : "Withdraw application") { confirmWithdraw = true }
                .buttonStyle(.plain)
                .font(.subheadline.weight(.semibold))
                .underline()
                .padding(.top, 2)
                .disabled(busy)
        }
    }

    private func title(_ status: RegistrationStatus) -> String {
        switch status {
        case .pending: return "Application received"
        case .approved: return "You're approved! Confirm your spot"
        case .confirmed: return "You're confirmed!"
        case .waitlisted: return "You're on the waitlist"
        case .declined: return "Application not accepted"
        }
    }

    private func explanation(_ status: RegistrationStatus) -> String {
        switch status {
        case .pending: return "Organizers are reviewing applications. We'll email you with their decision."
        case .approved: return "Tap \"Confirm my spot\" in the email we sent to \(email). You can't form a team or check in until you do."
        case .confirmed: return "Form your team below, and show your pass at check-in."
        case .waitlisted: return "We'll email you if a spot opens up."
        case .declined: return "Unfortunately there isn't a spot for you at this event."
        }
    }
}

/// Organizers: how many applications are in each state, with a way in to review them.
struct EventApplicationsCard: View {
    let eventId: String
    let statuses: [RegistrationStatus]

    private func count(_ status: RegistrationStatus) -> Int { statuses.filter { $0 == status }.count }

    private var breakdown: String {
        RegistrationStatus.allCases.map { "\(count($0)) \($0.label.lowercased())" }.joined(separator: " · ")
    }

    var body: some View {
        let pending = count(.pending)
        AppCard(watermark: "envelope.fill") {
            VStack(alignment: .leading, spacing: 6) {
                Text("Applications").font(.headline)
                Text(breakdown).font(.subheadline).foregroundStyle(Palette.onSurfaceVariant)
                NavigationLink(value: Route.applications(eventId: eventId)) {
                    Text(pending > 0 ? "Review \(pending) pending" : "Review applications")
                }
                .buttonStyle(.primary)
            }
        }
    }
}

/// Participants: their team for this event, or what has to happen before they can have one.
struct EventTeamCard: View {
    let eventId: String
    let team: Project?
    let status: RegistrationStatus?
    let eventOver: Bool
    let teamsOpen: Bool

    private var openLabel: String {
        if eventOver { return "View project" }
        return teamsOpen ? "Manage, edit or switch team" : "Edit project"
    }

    var body: some View {
        AppCard(watermark: "person.3.fill") {
            VStack(alignment: .leading, spacing: 6) {
                Text("Your team").font(.headline)
                lines
            }
        }
    }

    @ViewBuilder
    private var lines: some View {
        if let team {
            Text(team.title).font(.subheadline.weight(.semibold))
            Text(team.teamLabel).font(.caption).foregroundStyle(Palette.onSurfaceVariant)
            NavigationLink(value: Route.team(eventId: eventId)) { Text(openLabel) }
                .buttonStyle(.outline)
        } else if eventOver {
            Text("You didn't submit a project for this event.").font(.subheadline)
        } else if !teamsOpen {
            Text("Teams are locked for this event, and you're not on one.").font(.subheadline)
        } else if status == .approved {
            Text("Confirm your spot from the email first, then you can start or join a team.").font(.subheadline)
        } else if status != .confirmed {
            Text("Once you're approved and have confirmed your spot, you can start a team project or join your teammates'. No need to wait for check-in.")
                .font(.subheadline)
        } else {
            Text("Start a team project, or join your teammates with their team code.").font(.subheadline)
            NavigationLink(value: Route.team(eventId: eventId)) { Text("Create or join a team") }
                .buttonStyle(.primary)
        }
    }
}

/// Organizers: all projects, leading to judges, the leaderboard and results. Judges: theirs to score.
struct EventProjectsCard: View {
    let eventId: String
    let count: Int
    let judging: Bool

    var body: some View {
        AppCard(watermark: "star.fill") {
            VStack(alignment: .leading, spacing: 6) {
                Text("Projects").font(.headline)
                Text(judging ? "\(count) assigned to you" : "\(count) submitted")
                    .font(.subheadline)
                    .foregroundStyle(Palette.onSurfaceVariant)
                NavigationLink(value: Route.eventProjects(eventId: eventId)) {
                    Text(judging ? "Judge projects" : "Judges, leaderboard & results")
                }
                .buttonStyle(.primary)
                .disabled(count == 0)
            }
        }
    }
}
