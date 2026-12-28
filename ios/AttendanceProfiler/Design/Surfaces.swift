import SwiftUI

/// The backdrop behind every screen: a wash of the theme's colours with large, slowly turning
/// watermark shapes.
struct AppBackground: View {
    @State private var turning = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Palette.backdropTop, Palette.background, Palette.backdropBottom], startPoint: .topLeading, endPoint: .bottomTrailing)
            GeometryReader { proxy in
                ZStack {
                    BlobShape(points: 8)
                        .fill(Palette.primary.opacity(0.07))
                        .frame(width: 320, height: 320)
                        .rotationEffect(.degrees(turning ? 360 : 0))
                        .position(x: proxy.size.width * 0.85, y: proxy.size.height * 0.12)
                    BlobShape(points: 6)
                        .fill(Palette.tertiary.opacity(0.07))
                        .frame(width: 380, height: 380)
                        .rotationEffect(.degrees(turning ? -360 : 0))
                        .position(x: proxy.size.width * 0.1, y: proxy.size.height * 0.55)
                    BlobShape(points: 10)
                        .fill(Palette.secondary.opacity(0.06))
                        .frame(width: 300, height: 300)
                        .rotationEffect(.degrees(turning ? 360 : 0))
                        .position(x: proxy.size.width * 0.9, y: proxy.size.height * 0.92)
                }
            }
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.linear(duration: 120).repeatForever(autoreverses: false)) { turning = true }
        }
        .accessibilityHidden(true)
    }
}

/// A soft scalloped circle, like Material's cookie shapes.
struct BlobShape: Shape {
    var points: Int = 8
    var depth: CGFloat = 0.12

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        var path = Path()
        let steps = 180
        for step in 0...steps {
            let angle = CGFloat(step) / CGFloat(steps) * 2 * .pi
            let r = radius * (1 - depth + depth * cos(angle * CGFloat(points)))
            let point = CGPoint(x: center.x + r * cos(angle), y: center.y + r * sin(angle))
            if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

extension View {
    /// Puts the shared backdrop behind a screen and hides the system's own list background. The
    /// navigation bar keeps its standard behaviour: clear at the top, frosted once content scrolls
    /// under it, so the title stays readable.
    func appScreen() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            // Before Liquid Glass the bar is kept frosted: left automatic, it turned clear over a
            // form's last fields. A glass bar floats over the content and needs no backing.
            .toolbarBackground(BottomBar.isGlass ? .automatic : .visible, for: .tabBar)
            .tint(Palette.primary)
    }

    /// For a screen with no navigation bar: frosts the status bar area so scrolled content doesn't
    /// run under the clock.
    func statusBarBackdrop() -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            Color.clear.frame(height: 0).background(.ultraThinMaterial)
        }
    }

    /// Fades and lifts content into place the first time it is shown.
    func appear() -> some View { modifier(AppearModifier()) }
}

private struct AppearModifier: ViewModifier {
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 10)
            .onAppear { withAnimation(.easeOut(duration: 0.35)) { shown = true } }
    }
}

/// The standard card. Coloured cards (`fill`) are reserved for status and hero content.
struct AppCard<Content: View>: View {
    var cornerRadius: CGFloat = Corner.large
    var fill: Color = Palette.neuSurface
    var foreground: Color = Palette.onSurface
    /// A large, faint SF Symbol in the bottom corner.
    var watermark: String? = nil
    var padding: CGFloat = 14
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(foreground)
            .background(alignment: .bottomTrailing) {
                if let watermark {
                    Image(systemName: watermark)
                        .font(.system(size: 96))
                        .foregroundStyle(foreground.opacity(0.07))
                        .rotationEffect(.degrees(-14))
                        .offset(x: 18, y: 18)
                        .accessibilityHidden(true)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .neuRaised(cornerRadius: cornerRadius, fill: fill)
            .appear()
    }
}

/// A compact list row in the card style: something on the left, a title with one detail line, and
/// something on the right. Wrap it in a Button or NavigationLink to make it tappable.
///
/// Always label the closures (`leading:` / `trailing:`); an unlabelled trailing closure is ambiguous.
struct ListRow<Leading: View, Trailing: View>: View {
    let title: String
    var detail: String? = nil
    var highlighted = false
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            leading
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.onSurface)
                if let detail, !detail.isEmpty {
                    Text(detail).font(.caption).foregroundStyle(Palette.onSurfaceVariant)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .multilineTextAlignment(.leading)
            trailing
                .font(.caption.weight(.medium))
                .foregroundStyle(Palette.onSurfaceVariant)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .neuRaised(cornerRadius: Corner.medium, fill: highlighted ? Palette.secondaryContainer : Palette.neuSurface, elevation: 4)
        .appear()
    }
}

extension ListRow where Leading == EmptyView {
    init(title: String, detail: String? = nil, highlighted: Bool = false, @ViewBuilder trailing: () -> Trailing) {
        self.init(title: title, detail: detail, highlighted: highlighted, leading: { EmptyView() }, trailing: trailing)
    }
}

extension ListRow where Trailing == EmptyView {
    init(title: String, detail: String? = nil, highlighted: Bool = false, @ViewBuilder leading: () -> Leading) {
        self.init(title: title, detail: detail, highlighted: highlighted, leading: leading, trailing: { EmptyView() })
    }
}

extension ListRow where Leading == EmptyView, Trailing == EmptyView {
    init(title: String, detail: String? = nil, highlighted: Bool = false) {
        self.init(title: title, detail: detail, highlighted: highlighted, leading: { EmptyView() }, trailing: { EmptyView() })
    }
}

/// The scrolling body of a screen: a column with the standard margins and spacing.
struct ScreenScroll<Content: View>: View {
    var spacing: CGFloat = 10
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: spacing) { content }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}

/// A section heading, optionally with a shortcut on the same line.
struct SectionHeader: View {
    let title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack {
            Text(title).font(.headline).foregroundStyle(Palette.onSurface)
            Spacer()
            if let actionTitle, let action {
                Button(action: action) {
                    HStack(spacing: 2) {
                        Text(actionTitle)
                        Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                    }
                    .font(.subheadline.weight(.medium))
                }
            }
        }
        .padding(.top, 4)
    }
}

/// Lays children out in rows and wraps to the next row when they don't fit, like chips.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let arrangement = arrange(width: bounds.width, subviews: subviews)
        for (index, origin) in arrangement.origins.enumerated() {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y),
                proposal: ProposedViewSize(width: min(arrangement.sizes[index].width, bounds.width), height: nil)
            )
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (size: CGSize, origins: [CGPoint], sizes: [CGSize]) {
        var origins: [CGPoint] = []
        var sizes: [CGSize] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: width.isFinite ? width : nil, height: nil))
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            sizes.append(size)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return (CGSize(width: widest, height: y + rowHeight), origins, sizes)
    }
}

/// Shows a short message at the bottom of the screen for a few seconds, like Android's snackbar.
struct MessageBanner: ViewModifier {
    @Binding var message: String?

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let message {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(Palette.background)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: Corner.small, style: .continuous).fill(Palette.onSurface))
                    .padding(16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: message) {
                        try? await Task.sleep(nanoseconds: 4_000_000_000)
                        if !Task.isCancelled { withAnimation { self.message = nil } }
                    }
                    .onTapGesture { withAnimation { self.message = nil } }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: message)
    }
}

extension View {
    func messageBanner(_ message: Binding<String?>) -> some View { modifier(MessageBanner(message: message)) }
}
