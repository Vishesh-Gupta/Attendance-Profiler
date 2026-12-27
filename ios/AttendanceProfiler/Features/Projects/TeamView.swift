import SwiftUI
import AttendanceCore

/// A participant's team for one event: create or join it, share its code, edit the project, or leave.
struct TeamView: View {
    let eventId: String
    let me: UserProfile
    @StateObject private var event: Live<Event?>
    @StateObject private var team: Live<Project?>
    @StateObject private var registrations: Live<[Registration]>

    @State private var message: String?
    @State private var busy = false
    @State private var scanning = false
    @State private var confirmLeave = false

    init(eventId: String, me: UserProfile) {
        self.eventId = eventId
        self.me = me
        let repository = Services.shared.repository
        _event = StateObject(wrappedValue: repository.liveEvent(eventId))
        _team = StateObject(wrappedValue: repository.liveTeam(eventId: eventId, uid: me.uid))
        _registrations = StateObject(wrappedValue: repository.liveRegistrations(of: me.uid))
    }

    private var repository: Repository { Services.shared.repository }
    private var loaded: Bool { event.loaded && team.loaded && registrations.loaded }
    private var currentEvent: Event? { event.present() }
    private var currentTeam: Project? { team.present() }

    /// The person's application status; only confirmed people can create or join teams.
    private var application: RegistrationStatus? {
        registrations.or([]).first { $0.eventId == eventId }?.status
    }

    private var isLastMember: Bool { currentTeam?.memberIds == [me.uid] }

    var body: some View {
        content
            .navigationTitle(currentTeam?.title ?? "Your team")
            .navigationBarTitleDisplayMode(.inline)
            .appScreen()
            .messageBanner($message)
            .sheet(isPresented: $scanning) {
                QRScannerSheet(title: "Scan team QR code") { payload in
                    handleScan(payload)
                }
            }
            .alert(isLastMember ? "Delete project?" : "Leave team?", isPresented: $confirmLeave) {
                Button(isLastMember ? "Delete" : "Leave", role: .destructive) { leave() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(isLastMember
                     ? "You're the only member, so the project will be deleted. You can then join or start another team."
                     : "Your teammates keep the project. You can then join or start another team.")
            }
    }

    @ViewBuilder
    private var content: some View {
        if !loaded {
            LoadingView()
        } else if let currentEvent {
            page(currentEvent)
        } else {
            ScreenScroll { ProjectNote(text: "This event no longer exists.") }
        }
    }

    private func page(_ event: Event) -> some View {
        let today = EpochDay.today()
        // Membership (create, join, leave) locks at the team deadline; details stay editable until the end.
        let teamsOpen = event.teamsOpen(today)
        let editable = !event.isOver(today)
        return ScreenScroll {
            TeamHeader(event: event, teamsOpen: teamsOpen)
            if let currentTeam {
                teamSection(event: event, team: currentTeam, teamsOpen: teamsOpen, editable: editable)
            } else {
                noTeamSection(teamsOpen: teamsOpen)
            }
        }
    }

    // MARK: On a team

    @ViewBuilder
    private func teamSection(event: Event, team: Project, teamsOpen: Bool, editable: Bool) -> some View {
        if teamsOpen && team.members.count < Project.maxTeamSize {
            TeamCodeCard(event: event, team: team)
        }
        MembersCard(team: team, me: me)
        AppCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Project").font(.headline)
                ProjectForm(initial: team, editable: editable, busy: busy, submitLabel: "Save changes") { title, description, link in
                    saveProject(team, title, description, link)
                }
                .id(team.id)
            }
        }
        if teamsOpen {
            AppCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Switch teams").font(.headline)
                    Text("You can only be on one team per event. To join a different team, leave this one first.")
                        .font(.caption)
                        .foregroundStyle(Palette.onSurfaceVariant)
                    Button(isLastMember ? "Delete project & leave" : "Leave team") { confirmLeave = true }
                        .buttonStyle(.outline)
                        .disabled(busy)
                }
            }
        }
    }

    // MARK: Not on a team

    @ViewBuilder
    private func noTeamSection(teamsOpen: Bool) -> some View {
        if !teamsOpen {
            ProjectNote(text: "You're not on a team, and teams for this event are locked, so it's too late to create or join one.")
        } else if let status = application {
            switch status {
            case .confirmed:
                joinOrCreate
            case .approved:
                approvedCard
            case .pending, .waitlisted, .declined:
                ProjectNote(text: "Your application is \(status.label.lowercased()). Only people who are approved and have confirmed their spot can create or join teams. You'll get an email when organizers decide.")
            }
        } else {
            applyCard
        }
    }

    private var applyCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Apply to attend this event first. Once you're approved and confirm your spot, you can create or join a team.")
                    .font(.subheadline)
                Button("Apply to attend") { apply() }
                    .buttonStyle(.primary)
                    .disabled(busy)
            }
        }
    }

    private var approvedCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("You're approved! Tap \"Confirm my spot\" in the email we sent to \(me.email), then come back here to create or join a team.")
                    .font(.subheadline)
                Button("Resend confirmation email") { resendConfirmation() }
                    .buttonStyle(.outline)
                    .disabled(busy)
            }
        }
    }

    @ViewBuilder
    private var joinOrCreate: some View {
        AppCard {
            JoinTeamSection(busy: busy, onScan: { scanning = true }) { code in
                join(code)
            }
        }
        AppCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Or start a new team").font(.headline)
                Text("You'll get a team code to share. Up to \(Project.maxTeamSize) people per team, and each teammate needs a confirmed spot.")
                    .font(.caption)
                    .foregroundStyle(Palette.onSurfaceVariant)
                ProjectForm(initial: nil, editable: true, busy: busy, submitLabel: "Create team project") { title, description, link in
                    createProject(title, description, link)
                }
                .id("new")
            }
        }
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

    private func handleScan(_ payload: String) {
        guard let decoded = TeamCode.decodeQr(payload) else {
            message = "That isn't a team code. Ask a teammate to open their team page."
            return
        }
        guard decoded.eventId == eventId else {
            message = "That team code is for a different event."
            return
        }
        join(decoded.code)
    }

    private func join(_ code: String) {
        let repository = self.repository
        let eventId = self.eventId
        let me = self.me
        run("You joined the team") {
            try await repository.joinTeam(eventId: eventId, code: code, me: me)
        }
    }

    private func createProject(_ title: String, _ description: String, _ link: String) {
        let repository = self.repository
        let eventId = self.eventId
        let me = self.me
        run("Team created. Share your team code with teammates.") {
            _ = try await repository.createProject(eventId: eventId, me: me, title: title, description: description, link: link)
        }
    }

    private func saveProject(_ team: Project, _ title: String, _ description: String, _ link: String) {
        let repository = self.repository
        let eventId = self.eventId
        run("Project saved") {
            try await repository.updateProject(eventId: eventId, projectId: team.id, title: title, description: description, link: link)
        }
    }

    private func leave() {
        guard let target = currentTeam else { return }
        let repository = self.repository
        let me = self.me
        run("You left the team") {
            try await repository.leaveTeam(target, me: me)
        }
    }

    private func apply() {
        let repository = self.repository
        let eventId = self.eventId
        let uid = me.uid
        run("Application sent") {
            try await repository.register(eventId: eventId, uid: uid)
        }
    }

    private func resendConfirmation() {
        let repository = self.repository
        let eventId = self.eventId
        let uid = me.uid
        run("Sent. Check your email.") {
            try await repository.resendConfirmationEmail(eventId: eventId, uid: uid)
        }
    }
}

// MARK: - Header

/// The event's name and when its teams lock.
private struct TeamHeader: View {
    let event: Event
    let teamsOpen: Bool

    private var note: String {
        let deadline = Format.day(event.teamDeadlineEpochDay)
        return teamsOpen
            ? "Teams lock on \(deadline) (\(Event.teamLockDays) days before the event). After that you can't create, join or leave a team, but you can keep editing your project."
            : "Teams locked on \(deadline)."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(event.name).font(.headline).foregroundStyle(Palette.onSurface)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Image(systemName: teamsOpen ? "clock" : "lock.fill").font(.caption2)
                Text(note).font(.caption)
            }
            .foregroundStyle(teamsOpen ? Palette.onSurfaceVariant : Palette.error)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Team code

/// The code and QR code teammates use to join, side by side to save height.
private struct TeamCodeCard: View {
    let event: Event
    let team: Project

    private var display: String { TeamCode.display(team.id) }

    private var shareText: String {
        "Join my team \"\(team.title)\" for \(event.name) in Attendance Profiler. Team code: \(display)"
    }

    var body: some View {
        AppCard {
            HStack(alignment: .center, spacing: 14) {
                QRCodeView(content: TeamCode.qrPayload(eventId: event.id, code: team.id), label: "Team QR code \(display)")
                    .frame(width: 116, height: 116)
                    .padding(6)
                    // Codes need a white surround to scan, in dark mode too.
                    .background(RoundedRectangle(cornerRadius: Corner.small, style: .continuous).fill(Color.white))
                VStack(alignment: .leading, spacing: 4) {
                    Text("Team code").font(.subheadline.weight(.semibold))
                    Text(display)
                        .font(.system(.title3, design: .monospaced).weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .textSelection(.enabled)
                    Text("Teammates scan this or enter the code from their own account.")
                        .font(.caption)
                        .foregroundStyle(Palette.onSurfaceVariant)
                    ShareLink(item: shareText) {
                        Label("Share code", systemImage: "square.and.arrow.up")
                            .font(.subheadline.weight(.medium))
                    }
                    .tint(Palette.primary)
                    .padding(.top, 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

// MARK: - Members

private struct MembersCard: View {
    let team: Project
    let me: UserProfile

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Team (\(team.members.count)/\(Project.maxTeamSize))").font(.headline)
                ForEach(team.members) { member in
                    HStack(spacing: 12) {
                        Avatar(name: member.name, size: 32)
                        Text(member.uid == me.uid ? "\(member.name) (you)" : member.name).font(.subheadline)
                    }
                }
            }
        }
    }
}

// MARK: - Joining

private struct JoinTeamSection: View {
    let busy: Bool
    let onScan: () -> Void
    let onJoin: (String) -> Void
    @State private var code = ""

    private var normalized: String? { TeamCode.normalize(code) }
    private var invalid: Bool { !ProjectText.isBlank(code) && normalized == nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Join your team").font(.headline)
            Text("Scan the QR code on a teammate's team page, or type their team code.")
                .font(.caption)
                .foregroundStyle(Palette.onSurfaceVariant)
            Button(action: onScan) {
                Label("Scan team QR code", systemImage: "qrcode.viewfinder").frame(maxWidth: .infinity)
            }
            .buttonStyle(.primary)
            .disabled(busy)
            HStack(spacing: 8) {
                TextField("ABCDE-FGHJK", text: $code)
                    .font(.system(.body, design: .monospaced))
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .keyboardType(.asciiCapable)
                    .submitLabel(.join)
                    .onSubmit { submit() }
                    .appField()
                    .accessibilityLabel("Team code")
                Button("Join") { submit() }
                    .buttonStyle(.outline)
                    .disabled(normalized == nil || busy)
            }
            if invalid {
                Text("Team codes have \(TeamCode.length) letters and numbers, like ABCDE-FGHJK.")
                    .font(.caption)
                    .foregroundStyle(Palette.error)
            }
        }
        .onChange(of: code) { _, newValue in
            // Room for the code plus a dash or a few stray spaces.
            let limit = TeamCode.length + 4
            if newValue.count > limit { code = String(newValue.prefix(limit)) }
        }
    }

    private func submit() {
        guard !busy, let normalized else { return }
        onJoin(normalized)
    }
}

// MARK: - Project form

/// The project's name, description and link. Used both to start a team and to edit its project.
private struct ProjectForm: View {
    let initial: Project?
    let editable: Bool
    let busy: Bool
    let submitLabel: String
    let onSubmit: (String, String, String) -> Void
    @State private var title: String
    @State private var description: String
    @State private var link: String

    init(initial: Project?, editable: Bool, busy: Bool, submitLabel: String, onSubmit: @escaping (String, String, String) -> Void) {
        self.initial = initial
        self.editable = editable
        self.busy = busy
        self.submitLabel = submitLabel
        self.onSubmit = onSubmit
        _title = State(initialValue: initial?.title ?? "")
        _description = State(initialValue: initial?.description ?? "")
        _link = State(initialValue: initial?.link ?? "")
    }

    // Keep these limits in sync with firebase/firestore.rules.
    private var valid: Bool {
        !ProjectText.isBlank(title) && ProjectText.length(title) <= 100
            && !ProjectText.isBlank(description) && ProjectText.length(description) <= 5000
            && ProjectText.length(link) <= 500
    }

    private var changed: Bool {
        guard let initial else { return true }
        return title != initial.title || description != initial.description || link != initial.link
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FormField(label: "Project name") {
                TextField("Project name", text: $title)
            }
            FormField(label: "What did you build?") {
                TextField("What did you build?", text: $description, axis: .vertical).lineLimit(4...10)
            }
            FormField(label: "Link (GitHub, Devpost, demo…)") {
                TextField("https://", text: $link)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            if editable {
                Button {
                    onSubmit(title, description, link)
                } label: {
                    Text(submitLabel).frame(maxWidth: .infinity)
                }
                .buttonStyle(.primary)
                .disabled(!valid || !changed || busy)
            }
        }
        .disabled(!editable)
    }
}

/// A text field with its name above it, so the name stays visible once something is typed.
private struct FormField<Field: View>: View {
    let label: String
    @ViewBuilder var field: Field

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.caption).foregroundStyle(Palette.onSurfaceVariant)
            field
                .font(.subheadline)
                .appField()
                .accessibilityLabel(label)
        }
    }
}
