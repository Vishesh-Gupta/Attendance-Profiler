import SwiftUI
import AttendanceCore

// The staff half of the event screen: scanning passes, checking people in by name, and who has arrived.

/// What happened to the latest check-in attempt.
enum EventScanOutcome {
    case done(CheckInResult, CheckInMethod)
    case notAPass
    case failed(String)

    enum Tone { case good, caution, bad }

    var tone: Tone {
        guard case .done(let result, _) = self else { return .bad }
        switch result {
        case .checkedIn: return .good
        case .alreadyCheckedIn: return .caution
        case .notApproved, .unknownUser: return .bad
        }
    }
}

struct EventArrival: Identifiable {
    let user: UserProfile?
    let checkIn: CheckIn
    var id: String { checkIn.userId }
}

/// The scan button and the result of the latest scan, or why the desk is closed.
struct EventCheckInDesk: View {
    let event: Event
    let lastScan: EventScanOutcome?
    let canApprove: Bool
    let busy: Bool
    let onScan: () -> Void
    let onDismiss: () -> Void
    let onApproveAndCheckIn: (UserProfile, CheckInMethod) -> Void

    var body: some View {
        let today = EpochDay.today()
        SectionHeader(title: "Check-in desk")
        if !event.checkInOpen(today) {
            Text(event.isOver(today)
                 ? "This event has ended, so check-in is closed."
                 : "Check-in opens on \(Format.day(event.checkInOpensEpochDay)), the day before the event starts.")
                .font(.subheadline)
                .foregroundStyle(Palette.onSurfaceVariant)
        } else {
            if let lastScan {
                ScanResultCard(outcome: lastScan, canApprove: canApprove, busy: busy, onDismiss: onDismiss, onApproveAndCheckIn: onApproveAndCheckIn)
            }
            Button(action: onScan) {
                Label(lastScan == nil ? "Scan QR pass" : "Scan next", systemImage: "qrcode.viewfinder")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.primary)
            .disabled(busy)
        }
    }
}

/// Solid green, amber or red, readable at arm's length across a desk.
private struct ScanResultCard: View {
    let outcome: EventScanOutcome
    let canApprove: Bool
    let busy: Bool
    let onDismiss: () -> Void
    let onApproveAndCheckIn: (UserProfile, CheckInMethod) -> Void

    private var fill: Color {
        switch outcome.tone {
        case .good: return Palette.success
        case .caution: return Palette.warning
        case .bad: return Palette.error
        }
    }

    private var title: String {
        switch outcome {
        case .done(let result, _):
            switch result {
            case .checkedIn(let user): return "Checked in: \(user.name)"
            case .alreadyCheckedIn(let user): return "Already checked in: \(user.name)"
            case .notApproved(let user, let status): return (status == .approved ? "Not confirmed: " : "Not approved: ") + user.name
            case .unknownUser: return "Unknown person"
            }
        case .notAPass: return "Not a check-in pass"
        case .failed: return "Check-in failed"
        }
    }

    private var detail: String {
        switch outcome {
        case .done(let result, _):
            switch result {
            case .checkedIn(let user), .alreadyCheckedIn(let user): return user.role.label
            case .notApproved(_, let status):
                let application = status.map { "Application: \($0.label.lowercased())." } ?? "They never applied."
                return application + (canApprove ? "" : " Ask an organizer.")
            case .unknownUser: return "This pass doesn't match any account."
            }
        case .notAPass: return "Ask them to open My pass in the app."
        case .failed(let message): return message
        }
    }

    /// The person an organizer can approve on the spot, if that is what stopped the check-in.
    private var approvable: (user: UserProfile, status: RegistrationStatus?, method: CheckInMethod)? {
        guard canApprove, case .done(let result, let method) = outcome, case .notApproved(let user, let status) = result else { return nil }
        return (user, status, method)
    }

    var body: some View {
        // The page background is near white in light mode and near black in dark, the opposite of
        // the status colours, so it reads on all three.
        let onFill = Palette.background
        AppCard(cornerRadius: Corner.extraLarge, fill: fill, foreground: onFill, padding: 16) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(title).font(.title3.weight(.bold))
                    Text(detail).font(.subheadline)
                    if let person = approvable {
                        Button {
                            onApproveAndCheckIn(person.user, person.method)
                        } label: {
                            Text(person.status == .approved ? "Confirm & check in" : "Approve & check in")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(fill)
                                .padding(.horizontal, 18)
                                .frame(minHeight: 40)
                                .background(Capsule().fill(onFill))
                        }
                        .buttonStyle(.plain)
                        .disabled(busy)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Button(action: onDismiss) {
                    Image(systemName: "xmark").font(.subheadline.weight(.bold)).frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss")
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// For people without a pass: find them by name or email and check them in.
struct EventManualCheckIn: View {
    let people: [UserProfile]
    let applications: [String: RegistrationStatus]
    let checkedInIds: Set<String>
    let canApprove: Bool
    let busy: Bool
    let onCheckIn: (UserProfile) -> Void
    let onApproveAndCheckIn: (UserProfile) -> Void
    @State private var query = ""

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var matches: [UserProfile] {
        let q = trimmed
        guard !q.isEmpty else { return [] }
        let found = people.filter { person in
            person.name.localizedCaseInsensitiveContains(q)
                || person.email.localizedCaseInsensitiveContains(q)
                || person.organization.localizedCaseInsensitiveContains(q)
        }
        return Array(found.prefix(20))
    }

    var body: some View {
        let found = matches
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Palette.onSurfaceVariant)
            TextField("No pass? Search by name or email", text: $query)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Palette.outline)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .font(.subheadline)
        .appField()
        ForEach(found) { person in
            PersonMatchRow(
                person: person,
                application: applications[person.uid],
                checkedIn: checkedInIds.contains(person.uid),
                canApprove: canApprove,
                busy: busy,
                onCheckIn: {
                    onCheckIn(person)
                    query = ""
                },
                onApproveAndCheckIn: {
                    onApproveAndCheckIn(person)
                    query = ""
                }
            )
        }
        if !trimmed.isEmpty && found.isEmpty {
            Text("No one matches. They need to create an account first.")
                .font(.subheadline)
                .foregroundStyle(Palette.onSurfaceVariant)
        }
    }
}

private struct PersonMatchRow: View {
    let person: UserProfile
    let application: RegistrationStatus?
    let checkedIn: Bool
    let canApprove: Bool
    let busy: Bool
    let onCheckIn: () -> Void
    let onApproveAndCheckIn: () -> Void

    /// Participants must have a confirmed spot before they can be checked in.
    private var needsApproval: Bool { person.role == .participant && application != .confirmed }

    private var detail: String {
        var text = "\(person.email) · \(person.role.label)"
        if person.role == .participant { text += " · \(application?.label ?? "Didn't apply")" }
        return text
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            HStack(spacing: 12) {
                EventPersonLine(name: person.name, title: person.name, detail: detail)
                trailing
            }
            // The approve button is too wide to share a line with the name.
            if !checkedIn && needsApproval && canApprove {
                Button(application == .approved ? "Confirm & check in" : "Approve & check in", action: onApproveAndCheckIn)
                    .buttonStyle(.primary)
                    .disabled(busy)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .neuRaised(cornerRadius: Corner.medium, elevation: 4)
    }

    @ViewBuilder
    private var trailing: some View {
        if checkedIn {
            Image(systemName: "checkmark")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Palette.success)
                .accessibilityLabel("Already checked in")
        } else if needsApproval {
            if !canApprove {
                Text(application == .approved ? "Not confirmed" : "Not approved")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Palette.error)
            }
        } else {
            Button("Check in", action: onCheckIn)
                .buttonStyle(.primary)
                .disabled(busy)
        }
    }
}

/// An avatar with a name and one line of detail, as used in the desk's rows.
struct EventPersonLine: View {
    /// Picks the avatar's initials and colour.
    let name: String
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 12) {
            Avatar(name: name, size: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.onSurface)
                if !detail.isEmpty {
                    Text(detail).font(.caption).foregroundStyle(Palette.onSurfaceVariant).lineLimit(2)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Organizers get the numbers; all check-in staff get the list of arrivals, newest first.
struct EventAttendance: View {
    let summary: EventSummary?
    let arrivals: [EventArrival]
    /// Organizers can open an arrival's profile.
    let canOpenPeople: Bool
    let busy: Bool
    let onUndo: (String) -> Void

    var body: some View {
        SectionHeader(title: "Attendance")
        if let summary {
            StatGrid(items: [
                StatItem(label: "Checked in", value: "\(summary.checkedIn)", systemImage: "checkmark", emphasized: true),
                StatItem(label: "Confirmed", value: "\(summary.registered)", systemImage: "envelope.fill"),
                StatItem(label: "Not arrived", value: "\(summary.notYetArrived)", systemImage: "calendar"),
                StatItem(label: "First-timers", value: "\(summary.firstTimers)"),
                StatItem(label: "Returning", value: "\(summary.returning)"),
                StatItem(label: "Staff in", value: "\(summary.walkIns)"),
            ])
            let roles = Role.allCases.filter { summary.byRole[$0] != nil }
            if !roles.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(roles, id: \.self) { role in
                        Pill(text: "\(role.label): \(summary.byRole[role] ?? 0)", outlined: true)
                    }
                }
            }
        } else {
            Text("\(arrivals.count) checked in").font(.subheadline).foregroundStyle(Palette.onSurfaceVariant)
        }
        ForEach(arrivals) { arrival in
            ArrivalRow(arrival: arrival, canOpen: canOpenPeople, busy: busy, onUndo: { onUndo(arrival.id) })
        }
    }
}

private struct ArrivalRow: View {
    let arrival: EventArrival
    let canOpen: Bool
    let busy: Bool
    let onUndo: () -> Void

    private var detail: String {
        let time = arrival.checkIn.checkedInAt.formatted(date: .omitted, time: .shortened)
        var parts: [String] = []
        if let user = arrival.user {
            parts.append(user.role.label)
            if !user.organization.isEmpty { parts.append(user.organization) }
        }
        parts.append("\(time), \(arrival.checkIn.method == .qr ? "QR" : "manual")")
        return parts.joined(separator: " · ")
    }

    var body: some View {
        let line = EventPersonLine(name: arrival.user?.name ?? "", title: arrival.user?.name ?? "Unknown", detail: detail)
        HStack(spacing: 8) {
            // The undo button sits beside the link, not inside it, so each has its own tap.
            if canOpen {
                NavigationLink(value: Route.person(uid: arrival.id)) {
                    line.contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                line
            }
            Button(action: onUndo) {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.onSurfaceVariant)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
            .disabled(busy)
            .accessibilityLabel("Undo check-in")
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        .neuRaised(cornerRadius: Corner.medium, elevation: 4)
    }
}
