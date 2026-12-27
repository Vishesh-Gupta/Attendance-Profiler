import SwiftUI
import AttendanceCore

/// One event with where the viewer stands with it.
private struct EventRow: Identifiable {
    let event: Event
    let checkedIn: Bool
    let application: RegistrationStatus?
    /// Check-in staff only: how many people have arrived.
    let checkedInCount: Int?
    var id: String { event.id }
}

private enum EventsMode: String, CaseIterable, Identifiable {
    case list = "List"
    case calendar = "Calendar"
    var id: String { rawValue }
}

/// The Events tab: every event as a list or on a month calendar.
struct EventsView: View {
    let me: UserProfile
    @StateObject private var events: Live<[Event]>
    @StateObject private var checkIns: Live<[CheckIn]>
    @StateObject private var registrations: Live<[Registration]>
    @State private var mode: EventsMode = .list
    @State private var month: EventMonth = EventMonth.containing(EpochDay.today())
    @State private var selectedDay: Int = EpochDay.today()

    init(me: UserProfile) {
        self.me = me
        let repository = Services.shared.repository
        _events = StateObject(wrappedValue: repository.liveEvents())
        // Check-in staff see everyone's check-ins (for counts); everyone else only their own.
        let checkIns: Live<[CheckIn]> = me.role.canCheckIn ? repository.liveAllCheckIns() : repository.liveCheckIns(of: me.uid)
        _checkIns = StateObject(wrappedValue: checkIns)
        _registrations = StateObject(wrappedValue: repository.liveRegistrations(of: me.uid))
    }

    private var rows: [EventRow]? {
        guard let loadedEvents = events.value, let loadedCheckIns = checkIns.value, let loadedRegistrations = registrations.value else { return nil }
        var counts: [String: Int] = [:]
        for checkIn in loadedCheckIns { counts[checkIn.eventId, default: 0] += 1 }
        let mine = Set(loadedCheckIns.filter { $0.userId == me.uid }.map(\.eventId))
        var applications: [String: RegistrationStatus] = [:]
        for registration in loadedRegistrations { applications[registration.eventId] = registration.status }
        let countsShown = me.role.canCheckIn
        return loadedEvents.map { event -> EventRow in
            EventRow(
                event: event,
                checkedIn: mine.contains(event.id),
                application: applications[event.id],
                checkedInCount: countsShown ? (counts[event.id] ?? 0) : nil
            )
        }
    }

    var body: some View {
        ScreenScroll {
            Picker("View", selection: $mode) {
                ForEach(EventsMode.allCases) { option in
                    Text(option.rawValue).tag(option)
                }
            }
            .pickerStyle(.segmented)
            if let rows {
                switch mode {
                case .list: EventsList(rows: rows, canManage: me.role.canManageEvents)
                case .calendar: calendar(rows)
                }
            } else {
                LoadingView()
            }
        }
        .navigationTitle("Events")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if me.role.canManageEvents {
                    NavigationLink(value: Route.eventEditor(eventId: nil)) {
                        Label("New event", systemImage: "plus").labelStyle(.titleAndIcon)
                    }
                }
            }
        }
        .appScreen()
    }

    @ViewBuilder
    private func calendar(_ rows: [EventRow]) -> some View {
        let onDay = rows.filter { $0.event.isOn(selectedDay) }.sorted { $0.event.startEpochDay < $1.event.startEpochDay }
        AppCard(padding: 10) {
            EventCalendar(events: rows.map(\.event), month: $month, selectedDay: $selectedDay)
        }
        SectionHeader(title: EpochDay.date(selectedDay).formatted(.dateTime.weekday(.wide).month(.wide).day()))
        if onDay.isEmpty {
            Text("Nothing scheduled.").font(.subheadline).foregroundStyle(Palette.onSurfaceVariant)
        }
        ForEach(onDay) { row in
            EventCardLink(row: row)
        }
    }
}

/// The list: the soonest event that hasn't ended leads, then the rest, then past events.
private struct EventsList: View {
    let rows: [EventRow]
    let canManage: Bool

    var body: some View {
        let today = EpochDay.today()
        let current = rows.filter { !$0.event.isOver(today) }.sorted { $0.event.startEpochDay < $1.event.startEpochDay }
        let past = rows.filter { $0.event.isOver(today) }
        if rows.isEmpty {
            EmptyState(
                systemImage: "calendar",
                title: "No events yet",
                message: canManage ? "Tap New event to create one, for example Hack the North." : "Check back once organizers add one."
            )
        }
        if let featured = current.first {
            SectionHeader(title: "Happening now & upcoming")
            NavigationLink(value: Route.event(featured.event.id)) {
                FeaturedEventCard(row: featured)
            }
            .buttonStyle(.plain)
            ForEach(Array(current.dropFirst())) { row in
                EventCardLink(row: row)
            }
        }
        if !past.isEmpty {
            SectionHeader(title: "Past")
            ForEach(past) { row in
                EventCardLink(row: row)
            }
        }
    }
}

/// The next event, given the most room on the screen.
private struct FeaturedEventCard: View {
    let row: EventRow

    var body: some View {
        let event = row.event
        HeroCard(accentKey: event.id, coverHeight: 64) {
            Pill(text: Format.countdown(event, today: EpochDay.today()), container: Palette.neuSurface, content: Palette.onSurface)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        } content: {
            Text(event.name).font(.title3.weight(.bold)).lineLimit(2)
            IconLine(systemImage: "calendar", text: Format.eventDates(event))
            if !event.location.isEmpty {
                IconLine(systemImage: "mappin.and.ellipse", text: event.location)
            }
            EventPills(row: row)
        }
        .contentShape(Rectangle())
    }
}

/// Where the viewer stands with an event, and for staff how many people have arrived.
private struct EventPills: View {
    let row: EventRow

    var body: some View {
        if row.checkedIn || row.application != nil || row.checkedInCount != nil {
            FlowLayout(spacing: 6) {
                if row.checkedIn {
                    Pill(text: "Checked in", systemImage: "checkmark", container: Palette.successContainer, content: Palette.onSuccessContainer)
                } else if let application = row.application {
                    StatusPill(status: application)
                }
                if let count = row.checkedInCount {
                    Pill(text: "\(count) checked in", outlined: true)
                }
            }
        }
    }
}

/// One event: its start date as a tile, then what it is and where the viewer stands with it.
private struct EventCardLink: View {
    let row: EventRow

    private var detail: String {
        [Format.eventDates(row.event), row.event.location].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var body: some View {
        let event = row.event
        NavigationLink(value: Route.event(event.id)) {
            AppCard(cornerRadius: Corner.medium, padding: 10) {
                HStack(spacing: 12) {
                    DateTile(epochDay: event.startEpochDay, accentKey: event.id, muted: event.isOver(EpochDay.today()))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(event.name).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.onSurface)
                        Text(detail).font(.caption).foregroundStyle(Palette.onSurfaceVariant)
                        EventPills(row: row)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Palette.outline)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
