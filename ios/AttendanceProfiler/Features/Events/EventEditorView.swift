import SwiftUI
import AttendanceCore

/// Organizers create an event, or edit the one with `eventId`.
struct EventEditorView: View {
    let eventId: String?
    let me: UserProfile
    @StateObject private var event: Live<Event?>

    init(eventId: String?, me: UserProfile) {
        self.eventId = eventId
        self.me = me
        let live: Live<Event?>
        if let eventId {
            live = Services.shared.repository.liveEvent(eventId)
        } else {
            let none: Event? = nil
            live = Live(constant: none)
        }
        _event = StateObject(wrappedValue: live)
    }

    private var existing: Event? { event.present() }

    var body: some View {
        content
            .navigationTitle(eventId == nil ? "New event" : "Edit event")
            .navigationBarTitleDisplayMode(.inline)
            .appScreen()
    }

    @ViewBuilder
    private var content: some View {
        if eventId != nil && !event.loaded {
            LoadingView()
        } else if eventId != nil && existing == nil {
            Text("This event no longer exists.")
                .font(.subheadline)
                .foregroundStyle(Palette.onSurface)
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            EventForm(existing: existing, me: me)
        }
    }
}

private struct EventForm: View {
    let existing: Event?
    let me: UserProfile
    // Seeded once: later changes to the stored event shouldn't overwrite what's being typed.
    @State private var name: String
    @State private var location: String
    @State private var details: String
    @State private var start: Date
    @State private var end: Date
    @State private var saving = false
    @State private var message: String?
    @Environment(\.dismiss) private var dismiss

    private static let maxNameLength = 100
    private static let maxLocationLength = 100
    private static let maxDescriptionLength = 2000

    init(existing: Event?, me: UserProfile) {
        self.existing = existing
        self.me = me
        let today = EpochDay.today()
        _name = State(initialValue: existing?.name ?? "")
        _location = State(initialValue: existing?.location ?? "")
        _details = State(initialValue: existing?.description ?? "")
        _start = State(initialValue: EpochDay.date(existing?.startEpochDay ?? today))
        _end = State(initialValue: EpochDay.date(existing?.endEpochDay ?? today))
    }

    private var startDay: Int { EpochDay.from(start) }
    /// Never before the start, and never more than the longest event the backend accepts.
    private var endDay: Int { min(max(EpochDay.from(end), startDay), startDay + Event.maxExtraDays) }

    private var valid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && name.count <= Self.maxNameLength
            && location.count <= Self.maxLocationLength
            && details.count <= Self.maxDescriptionLength
    }

    var body: some View {
        ScreenScroll(spacing: 12) {
            EditorField(label: "Name", invalid: name.count > Self.maxNameLength) {
                TextField("Name", text: $name).submitLabel(.next)
            }
            EditorField(label: "Location", invalid: location.count > Self.maxLocationLength) {
                TextField("Location", text: $location).submitLabel(.next)
            }
            dates
            EditorField(label: "Description (optional)", invalid: details.count > Self.maxDescriptionLength) {
                TextField("Description (optional)", text: $details, axis: .vertical).lineLimit(3...8)
            }
            notes
            Button(action: save) {
                Text(existing == nil ? "Create event" : "Save changes").frame(maxWidth: .infinity)
            }
            .buttonStyle(.primary)
            .disabled(saving || !valid)
        }
        .messageBanner($message)
    }

    private var dates: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Dates").font(.caption.weight(.medium)).foregroundStyle(Palette.onSurfaceVariant)
            AppCard(cornerRadius: Corner.medium, padding: 10) {
                VStack(spacing: 6) {
                    DatePicker("Starts", selection: $start, displayedComponents: .date)
                    DatePicker("Ends", selection: $end, in: EpochDay.date(startDay)...EpochDay.date(startDay + Event.maxExtraDays), displayedComponents: .date)
                }
                .font(.subheadline)
            }
            Text("Events can last at most \(Event.maxExtraDays + 1) days")
                .font(.caption)
                .foregroundStyle(Palette.onSurfaceVariant)
        }
        // Moving the start keeps the event the same length, so the end stays within the limit.
        .onChange(of: start) { oldStart, newStart in
            let length = min(max(EpochDay.from(end) - EpochDay.from(oldStart), 0), Event.maxExtraDays)
            end = EpochDay.date(EpochDay.from(newStart) + length)
        }
    }

    @ViewBuilder
    private var notes: some View {
        Text("Teams lock, and accepted people can no longer withdraw, \(Event.teamLockDays) days before the start (\(Format.day(startDay - Event.teamLockDays))).")
            .font(.caption)
            .foregroundStyle(Palette.onSurfaceVariant)
        if let existing, startDay != existing.startEpochDay {
            Text("Moving the start date moves that deadline too. Tell attendees about the new dates yourself: the app doesn't email them.")
                .font(.caption)
                .foregroundStyle(Palette.error)
        }
    }

    private func save() {
        let repository = Services.shared.repository
        let first = startDay
        let last = endDay
        saving = true
        Task { @MainActor in
            do {
                if let existing {
                    try await repository.updateEvent(eventId: existing.id, name: name, location: location, description: details, startEpochDay: first, endEpochDay: last)
                } else {
                    _ = try await repository.createEvent(name: name, location: location, description: details, startEpochDay: first, endEpochDay: last, createdBy: me.uid)
                }
                dismiss()
            } catch {
                saving = false
                message = userMessage(error)
            }
        }
    }
}

/// A labelled text field in the pressed-in style, outlined in red when its text is too long.
private struct EditorField<Field: View>: View {
    let label: String
    let invalid: Bool
    @ViewBuilder var field: Field

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption.weight(.medium)).foregroundStyle(invalid ? Palette.error : Palette.onSurfaceVariant)
            field
                .font(.subheadline)
                .appField()
                .overlay(
                    RoundedRectangle(cornerRadius: Corner.small, style: .continuous)
                        .stroke(invalid ? Palette.error : Color.clear, lineWidth: 1)
                )
        }
    }
}
