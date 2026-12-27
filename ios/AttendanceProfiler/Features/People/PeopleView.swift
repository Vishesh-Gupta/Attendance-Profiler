import SwiftUI
import AttendanceCore

private enum PeopleSort: String, CaseIterable, Identifiable {
    case name = "Name"
    case mostEvents = "Most events"
    case rate = "Attendance"
    case noShows = "No-shows"

    var id: String { rawValue }
    var label: String { rawValue }
}

private struct PersonEntry: Identifiable {
    let user: UserProfile
    let profile: AttendanceProfile
    var id: String { user.uid }
}

/// Organizers only: everyone with an account, profiled by attendance.
struct PeopleView: View {
    let me: UserProfile

    @StateObject private var userList: Live<[UserProfile]>
    @StateObject private var eventList: Live<[Event]>
    @StateObject private var checkInList: Live<[CheckIn]>
    @StateObject private var registrationList: Live<[Registration]>

    @State private var query = ""
    @State private var sort = PeopleSort.name
    @State private var roleFilter: Role? = nil

    init(me: UserProfile) {
        self.me = me
        let repository = Services.shared.repository
        // Only organizers may read everyone's records; the tab is hidden from other roles.
        if me.role.canSeeEveryone {
            _userList = StateObject(wrappedValue: repository.liveUsers())
            _eventList = StateObject(wrappedValue: repository.liveEvents())
            _checkInList = StateObject(wrappedValue: repository.liveAllCheckIns())
            _registrationList = StateObject(wrappedValue: repository.liveAllRegistrations())
        } else {
            _userList = StateObject(wrappedValue: Live(constant: []))
            _eventList = StateObject(wrappedValue: Live(constant: []))
            _checkInList = StateObject(wrappedValue: Live(constant: []))
            _registrationList = StateObject(wrappedValue: Live(constant: []))
        }
    }

    /// Everyone with their profile, or nil while any of the four lists is still loading.
    private var people: [PersonEntry]? {
        guard let allUsers = userList.value,
              let allEvents = eventList.value,
              let allCheckIns = checkInList.value,
              let allRegistrations = registrationList.value else { return nil }
        let today = EpochDay.today()
        // Group once, rather than searching every check-in for every person.
        var attended: [String: Set<String>] = [:]
        for checkIn in allCheckIns { attended[checkIn.userId, default: []].insert(checkIn.eventId) }
        // Only confirmed spots mean someone was expected; others can't be no-shows.
        var registered: [String: Set<String>] = [:]
        for registration in allRegistrations where registration.confirmed {
            registered[registration.userId, default: []].insert(registration.eventId)
        }
        return allUsers.map { user -> PersonEntry in
            let profile = Profiler.profile(
                allEvents: allEvents,
                attendedEventIds: attended[user.uid] ?? Set<String>(),
                registeredEventIds: registered[user.uid] ?? Set<String>(),
                today: today
            )
            return PersonEntry(user: user, profile: profile)
        }
    }

    private func visible(_ all: [PersonEntry]) -> [PersonEntry] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = all.filter { entry -> Bool in
            if let roleFilter, entry.user.role != roleFilter { return false }
            if q.isEmpty { return true }
            return matches(entry.user.name, q) || matches(entry.user.email, q) || matches(entry.user.organization, q)
        }
        // Ties fall back to the name, so the order doesn't jump around as data refreshes.
        func byName(_ a: PersonEntry, _ b: PersonEntry) -> Bool { a.user.name.lowercased() < b.user.name.lowercased() }
        switch sort {
        case .name:
            return filtered.sorted(by: byName)
        case .mostEvents:
            return filtered.sorted { a, b in
                a.profile.eventsAttended != b.profile.eventsAttended ? a.profile.eventsAttended > b.profile.eventsAttended : byName(a, b)
            }
        case .rate:
            return filtered.sorted { a, b in
                a.profile.attendanceRate != b.profile.attendanceRate ? a.profile.attendanceRate > b.profile.attendanceRate : byName(a, b)
            }
        case .noShows:
            return filtered.sorted { a, b in
                a.profile.noShows != b.profile.noShows ? a.profile.noShows > b.profile.noShows : byName(a, b)
            }
        }
    }

    private func matches(_ text: String, _ q: String) -> Bool {
        text.range(of: q, options: .caseInsensitive) != nil
    }

    var body: some View {
        // The search and chips stay put above the list, so they are always within reach.
        VStack(spacing: 6) {
            PeopleSearchField(query: $query)
                .padding(.horizontal, 16)
            roleChips
            sortChips
            list
        }
        .navigationTitle("People")
        .appScreen()
    }

    private var roleChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                PeopleChip(label: "Everyone", selected: roleFilter == nil) { roleFilter = nil }
                ForEach(Role.allCases, id: \.self) { (role: Role) in
                    PeopleChip(label: role.label, selected: roleFilter == role) { roleFilter = role }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 1)
        }
    }

    private var sortChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Text("Sort:")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.onSurfaceVariant)
                ForEach(PeopleSort.allCases) { (order: PeopleSort) in
                    PeopleChip(label: order.label, selected: sort == order) { sort = order }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 1)
        }
    }

    @ViewBuilder
    private var list: some View {
        if let all = people {
            let shown = visible(all)
            ScreenScroll(spacing: 8) {
                if shown.isEmpty {
                    EmptyState(systemImage: "person.2.fill", title: "No one found", message: "Try a different search or filter.")
                }
                ForEach(shown) { (entry: PersonEntry) in
                    NavigationLink(value: Route.person(uid: entry.user.uid)) {
                        PeopleRow(entry: entry)
                    }
                    .buttonStyle(.plain)
                }
            }
        } else {
            LoadingView()
        }
    }
}

/// A search box in the pressed-in field style.
private struct PeopleSearchField: View {
    @Binding var query: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.subheadline)
                .foregroundStyle(Palette.onSurfaceVariant)
                .accessibilityHidden(true)
            TextField("Search by name, email or school", text: $query)
                .font(.subheadline)
                .foregroundStyle(Palette.onSurface)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Palette.outline)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .appField()
    }
}

/// One person: the name and tier share a line and wrap apart only when they don't fit.
private struct PeopleRow: View {
    let entry: PersonEntry

    private var detail: String {
        let profile = entry.profile
        var text = "\(entry.user.role.label) · \(profile.eventsAttended) event(s) · \(Format.percent(profile.attendanceRate)) attendance"
        if profile.noShows > 0 { text += " · \(profile.noShows) no-show(s)" }
        return text
    }

    var body: some View {
        HStack(spacing: 12) {
            Avatar(name: entry.user.name, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                FlowLayout(spacing: 6) {
                    Text(entry.user.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.onSurface)
                    TierBadge(tier: entry.profile.tier)
                }
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(Palette.onSurfaceVariant)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Palette.outline)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .neuRaised(cornerRadius: Corner.medium, elevation: 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// A filter chip: filled when selected, outlined otherwise. Shared by the People screens.
struct PeopleChip: View {
    let label: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if selected {
                    Image(systemName: "checkmark").font(.system(size: 10, weight: .bold))
                }
                Text(label).lineLimit(1)
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(selected ? Palette.onSecondaryContainer : Palette.onSurfaceVariant)
            .padding(.horizontal, 11)
            .frame(minHeight: 30)
            .background(Capsule().fill(selected ? Palette.secondaryContainer : Color.clear))
            .overlay(Capsule().stroke(selected ? Color.clear : Palette.outlineVariant, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
