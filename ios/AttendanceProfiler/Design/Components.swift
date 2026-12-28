import SwiftUI
import AttendanceCore

// The shared pieces every screen is built from. They match the Android app's
// ui/components/Components.kt in look and in name where SwiftUI allows.

/// One tile of a `StatGrid`.
struct StatItem: Identifiable {
    let label: String
    let value: String
    var systemImage: String? = nil
    var emphasized = false
    var id: String { label }
}

/// A raised tile: the number and its label on the left, an icon tucked into the corner.
struct StatTile: View {
    let item: StatItem

    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            VStack(alignment: .leading, spacing: 0) {
                Text(item.value).font(.title3.weight(.bold)).contentTransition(.numericText())
                Text(item.label).font(.caption).opacity(0.75)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let systemImage = item.systemImage {
                NeuWell(size: 26) { Image(systemName: systemImage).font(.system(size: 12, weight: .semibold)) }
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .frame(maxHeight: .infinity, alignment: .top)
        .foregroundStyle(item.emphasized ? Palette.onPrimaryContainer : Palette.onSurface)
        .neuRaised(cornerRadius: Corner.medium, fill: item.emphasized ? Palette.primaryContainer : Palette.neuSurface, elevation: 4)
        .appear()
        .accessibilityElement(children: .combine)
    }
}

/// Stat tiles three to a row, or two where the screen is narrow or the text is large, so labels
/// have room and never break in the middle of a word.
struct StatGrid: View {
    let items: [StatItem]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let columns = typeSize >= .xLarge ? 2 : 3
        Grid(horizontalSpacing: 10, verticalSpacing: 10) {
            ForEach(Array(stride(from: 0, to: items.count, by: columns)), id: \.self) { start in
                GridRow {
                    ForEach(0..<columns, id: \.self) { offset in
                        if start + offset < items.count {
                            StatTile(item: items[start + offset])
                        } else {
                            Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                        }
                    }
                }
            }
        }
    }
}

/// How a total splits into parts: an inset bar with a legend underneath. Labels are singular
/// ("judge") and get an "s" for anything but one.
struct BreakdownBar: View {
    let parts: [(label: String, count: Int)]

    private let colors: [Color] = [Palette.primary, Palette.tertiary, Palette.secondary, Palette.outline]

    var body: some View {
        let total = max(parts.reduce(0) { $0 + $1.count }, 1)
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { proxy in
                HStack(spacing: 2) {
                    ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                        if part.count > 0 {
                            Capsule()
                                .fill(colors[index % colors.count])
                                .frame(width: max(6, (proxy.size.width - CGFloat(parts.count - 1) * 2) * CGFloat(part.count) / CGFloat(total)))
                        }
                    }
                }
            }
            .frame(height: 8)
            .padding(3)
            .neuInset(cornerRadius: 7)
            FlowLayout(spacing: 12) {
                ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                    HStack(spacing: 5) {
                        Circle().fill(colors[index % colors.count]).frame(width: 7, height: 7)
                        Text("\(part.count) \(part.label)\(part.count == 1 ? "" : "s")")
                            .font(.caption)
                            .foregroundStyle(Palette.onSurfaceVariant)
                    }
                }
            }
        }
    }
}

/// A small rounded label. Stays on one line.
struct Pill: View {
    let text: String
    var systemImage: String? = nil
    var container: Color = Palette.secondaryContainer
    var content: Color = Palette.onSecondaryContainer
    var outlined = false

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage { Image(systemName: systemImage).font(.system(size: 10, weight: .bold)) }
            Text(text).lineLimit(1)
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(outlined ? Palette.onSurfaceVariant : content)
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .background(
            Capsule().fill(outlined ? Color.clear : container)
        )
        .overlay(
            Capsule().stroke(outlined ? Palette.outlineVariant : Color.clear, lineWidth: 1)
        )
    }
}

struct TierBadge: View {
    let tier: AttendanceTier

    var body: some View {
        switch tier {
        case .veteran: Pill(text: tier.label, systemImage: "star.fill", container: Palette.tertiaryContainer, content: Palette.onTertiaryContainer)
        case .returning: Pill(text: tier.label, container: Palette.primaryContainer, content: Palette.onPrimaryContainer)
        case .firstTimer: Pill(text: tier.label, container: Palette.secondaryContainer, content: Palette.onSecondaryContainer)
        case .none: Pill(text: "New", outlined: true)
        }
    }
}

struct RoleBadge: View {
    let role: Role

    var body: some View {
        switch role {
        case .organizer: Pill(text: role.label, container: Palette.primaryContainer, content: Palette.onPrimaryContainer)
        case .judge, .volunteer: Pill(text: role.label, container: Palette.tertiaryContainer, content: Palette.onTertiaryContainer)
        case .participant: Pill(text: role.label, container: Palette.secondaryContainer, content: Palette.onSecondaryContainer)
        }
    }
}

/// An application's status, colour-coded the same way everywhere.
struct StatusPill: View {
    let status: RegistrationStatus
    /// A shorter label for tight spots, such as "Approved" instead of "Approved, awaiting confirmation".
    var short = false

    var body: some View {
        let text = short && status == .approved ? "Approved" : status.label
        switch status {
        case .confirmed: Pill(text: text, systemImage: "checkmark", container: Palette.successContainer, content: Palette.onSuccessContainer)
        case .approved: Pill(text: text, systemImage: "envelope.fill", container: Palette.warningContainer, content: Palette.onWarningContainer)
        case .declined: Pill(text: text, container: Palette.errorContainer, content: Palette.onErrorContainer)
        case .pending: Pill(text: text, outlined: true)
        case .waitlisted: Pill(text: text)
        }
    }
}

/// A person's initials in a circle, in that person's accent colour.
struct Avatar: View {
    let name: String
    var size: CGFloat = 40

    private var initials: String {
        let parts = name.split(whereSeparator: \.isWhitespace)
        let letters = [parts.first, parts.count > 1 ? parts.last : nil].compactMap { $0?.first }.map { String($0).uppercased() }
        return letters.isEmpty ? "?" : letters.joined()
    }

    var body: some View {
        let accent = Palette.accent(for: name.trimmingCharacters(in: .whitespaces).lowercased())
        Text(initials)
            .font(.system(size: size * 0.36, weight: .semibold))
            .foregroundStyle(accent.content)
            .frame(width: size, height: size)
            .neuRaised(cornerRadius: size / 2, fill: accent.container, elevation: size >= 48 ? 5 : 3)
            .accessibilityHidden(true)
    }
}

/// Generated cover art for an event: there are no bundled pictures. The shapes and colours are
/// picked by `key`, so an event always gets the same picture.
struct CoverArt<Overlay: View>: View {
    let key: String
    @ViewBuilder var overlay: Overlay
    @State private var drifting = false

    private var seed: Int { key.utf8.reduce(7) { ($0 &* 31 &+ Int($1)) & 0xFFFF } }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Palette.tertiary.opacity(0.85), Palette.primary.opacity(0.9)], startPoint: .topLeading, endPoint: .bottomTrailing)
            GeometryReader { proxy in
                ZStack {
                    BlobShape(points: 5 + seed % 4)
                        .fill(Color.white.opacity(0.16))
                        .frame(width: proxy.size.height * 1.5, height: proxy.size.height * 1.5)
                        .rotationEffect(.degrees(drifting ? 25 : 0))
                        .position(x: proxy.size.width * (0.55 + CGFloat(seed % 30) / 100), y: proxy.size.height * 0.9)
                    BlobShape(points: 6 + seed % 3)
                        .fill(Color.white.opacity(0.12))
                        .frame(width: proxy.size.height, height: proxy.size.height)
                        .rotationEffect(.degrees(drifting ? -20 : 0))
                        .position(x: proxy.size.width * 0.12, y: proxy.size.height * 0.1)
                    Circle()
                        .fill(Color.white.opacity(0.5))
                        .frame(width: 12, height: 12)
                        .position(x: proxy.size.width * (0.4 + CGFloat(seed % 20) / 100), y: proxy.size.height * 0.28)
                }
            }
            overlay
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .clipShape(RoundedRectangle(cornerRadius: Corner.large, style: .continuous))
        .onAppear {
            withAnimation(.easeInOut(duration: 9).repeatForever(autoreverses: true)) { drifting = true }
        }
    }
}

/// A card that leads a screen: cover art on top, details underneath, in the primary container colour.
struct HeroCard<Cover: View, Content: View>: View {
    let accentKey: String
    var coverHeight: CGFloat = 64
    @ViewBuilder var cover: Cover
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CoverArt(key: accentKey) { cover }
                .frame(height: coverHeight)
                .padding(6)
            VStack(alignment: .leading, spacing: 6) { content }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(Palette.onPrimaryContainer)
        .neuRaised(cornerRadius: Corner.extraLarge, fill: Palette.primaryContainer)
        .appear()
    }
}

/// Progress through named steps, such as Applied, Approved, Confirmed, Checked in. Every step gets
/// the same width and labels shrink to fit.
struct StepTracker: View {
    let steps: [String]
    /// How many steps are finished, counting from the first.
    let done: Int

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, label in
                let finished = index < done
                VStack(spacing: 4) {
                    ZStack {
                        HStack(spacing: 0) {
                            Rectangle().fill(index == 0 ? Color.clear : Palette.primary.opacity(finished ? 1 : 0.2)).frame(height: 2)
                            Color.clear.frame(width: 28, height: 2)
                            Rectangle().fill(index == steps.count - 1 ? Color.clear : Palette.primary.opacity(index + 1 < done ? 1 : 0.2)).frame(height: 2)
                        }
                        Circle()
                            .fill(finished ? Palette.primary : Palette.primary.opacity(0.12))
                            .frame(width: 24, height: 24)
                            .overlay {
                                if finished {
                                    Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(Palette.onPrimary)
                                } else {
                                    Text("\(index + 1)").font(.caption2.weight(.semibold))
                                }
                            }
                    }
                    Text(label)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .opacity(finished ? 1 : 0.7)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(min(done, steps.count)) of \(steps.count)" + (done > 0 ? ": \(steps[min(done, steps.count) - 1])" : ""))
    }
}

/// Attendance rate as a ring with the percentage in the middle, set into a well.
struct AttendanceRing: View {
    let rate: Double
    var size: CGFloat = 72
    @State private var shown = 0.0

    var body: some View {
        ZStack {
            Circle().stroke(Palette.surfaceContainerHighest.opacity(0.5), lineWidth: 7)
            Circle()
                .trim(from: 0, to: shown)
                .stroke(Palette.primary, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(Format.percent(rate)).font(.subheadline.weight(.bold)).foregroundStyle(Palette.onSurface)
        }
        .padding(8)
        .frame(width: size, height: size)
        .neuInset(cornerRadius: size / 2)
        .onAppear { withAnimation(.easeOut(duration: 0.9)) { shown = rate } }
        .onChange(of: rate) { _, newValue in withAnimation(.easeOut(duration: 0.5)) { shown = newValue } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Format.percent(rate)) attendance")
    }
}

/// An icon with a line of text beside it.
struct IconLine: View {
    let systemImage: String
    let text: String
    var secondary = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: systemImage).font(.footnote).frame(width: 18)
            Text(text).font(secondary ? .footnote : .subheadline)
        }
        .opacity(secondary ? 0.8 : 1)
    }
}

/// A picture built from shapes in theme colours, for empty and welcome screens.
struct Illustration: View {
    let systemImage: String
    var size: CGFloat = 96

    var body: some View {
        ZStack {
            BlobShape(points: 8).fill(Palette.primaryContainer)
            BlobShape(points: 6).fill(Palette.tertiaryContainer.opacity(0.7)).scaleEffect(0.72).offset(x: size * 0.16, y: size * 0.14)
            Image(systemName: systemImage).font(.system(size: size * 0.36, weight: .semibold)).foregroundStyle(Palette.onPrimaryContainer)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// What a screen shows when there is nothing to list.
struct EmptyState: View {
    let systemImage: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            Illustration(systemImage: systemImage)
            Text(title).font(.headline).foregroundStyle(Palette.onSurface)
            Text(message).font(.subheadline).foregroundStyle(Palette.onSurfaceVariant).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
    }
}

/// Shown while a screen's first data loads.
struct LoadingView: View {
    var body: some View {
        ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).padding(40)
    }
}

/// A person's attendance in one card: the ring, the headline, and the three streak numbers in a
/// strip along the bottom.
struct ProfileStatsCard: View {
    let profile: AttendanceProfile

    private var seenLine: String {
        guard let last = profile.lastSeen else { return "Check in to an event to start your record." }
        guard let first = profile.firstSeen, first.id != last.id else { return "Last seen at \(last.name)" }
        return "Last seen at \(last.name) · first at \(first.name) (\(Format.day(first.startEpochDay)))"
    }

    var body: some View {
        AppCard(watermark: "star.fill") {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 14) {
                    AttendanceRing(rate: profile.attendanceRate)
                    VStack(alignment: .leading, spacing: 3) {
                        TierBadge(tier: profile.tier)
                        Text(profile.eligibleEvents == 0 ? "No events yet" : "\(profile.eventsAttended) of \(profile.eligibleEvents) events attended")
                            .font(.subheadline.weight(.semibold))
                        Text(seenLine).font(.caption).foregroundStyle(Palette.onSurfaceVariant)
                    }
                }
                HStack(alignment: .top, spacing: 0) {
                    streak("Current streak", profile.currentStreak)
                    streak("Longest streak", profile.longestStreak)
                    streak("No-shows", profile.noShows)
                }
                .padding(.vertical, 8)
                .neuInset(cornerRadius: Corner.medium)
            }
        }
    }

    private func streak(_ label: String, _ value: Int) -> some View {
        VStack(spacing: 0) {
            Text("\(value)").font(.headline)
            Text(label).font(.caption2).foregroundStyle(Palette.onSurfaceVariant).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// One event in a person's history.
struct TimelineRow: View {
    let entry: TimelineEntry

    var body: some View {
        let (symbol, label, tint): (String, String, Color) = {
            switch entry.status {
            case .attended: return ("checkmark", "Attended", Palette.primary)
            case .noShow: return ("exclamationmark.triangle.fill", "Registered, didn't attend", Palette.error)
            case .missed: return ("xmark", "Didn't attend", Palette.outline)
            }
        }()
        ListRow(title: entry.event.name, detail: "\(Format.day(entry.event.startEpochDay)) · \(label)", leading: {
            Image(systemName: symbol).font(.footnote.weight(.bold)).foregroundStyle(tint).frame(width: 24)
        })
    }
}

/// The date of an event as a small calendar tile.
struct DateTile: View {
    let epochDay: Int
    var accentKey: String = ""
    /// Past events are greyed.
    var muted = false

    var body: some View {
        let date = EpochDay.date(epochDay)
        let accent = muted ? (container: Palette.surfaceContainerHighest, content: Palette.onSurfaceVariant) : Palette.accent(for: accentKey)
        VStack(spacing: 0) {
            Text(date.formatted(.dateTime.month(.abbreviated)).uppercased()).font(.system(size: 10, weight: .semibold))
            Text(date.formatted(.dateTime.day())).font(.title3.weight(.bold))
        }
        .foregroundStyle(accent.content)
        .frame(width: 44, height: 46)
        .background(RoundedRectangle(cornerRadius: Corner.small, style: .continuous).fill(accent.container))
        .accessibilityHidden(true)
    }
}
