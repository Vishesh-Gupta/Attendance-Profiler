import SwiftUI

// Soft, moulded surfaces: raised shapes catch a highlight on the top left and cast a tinted shadow
// to the bottom right; inset shapes look pressed into the backdrop.

extension View {
    /// Fills the view's background with a raised, moulded shape.
    func neuRaised(cornerRadius: CGFloat = Corner.large, fill: Color = Palette.neuSurface, elevation: CGFloat = 6) -> some View {
        // Worked out first: inline, the arithmetic made the expression too slow to type-check.
        let shadow: Color = Palette.neuShadow.opacity(0.55)
        let highlight: Color = Palette.neuHighlight.opacity(0.9)
        let down: CGFloat = elevation * 0.7
        let up: CGFloat = elevation * -0.6
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return background(
            shape
                .fill(fill)
                .shadow(color: shadow, radius: elevation, x: down, y: down)
                .shadow(color: highlight, radius: elevation, x: up, y: up)
        )
    }

    /// Fills the view's background with a shape that looks pressed in.
    func neuInset(cornerRadius: CGFloat = Corner.medium) -> some View {
        background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Palette.neuSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(Palette.neuShadow.opacity(0.6), lineWidth: 3)
                        .blur(radius: 3)
                        .offset(x: 2, y: 2)
                        .mask(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).fill(LinearGradient(colors: [.black, .clear], startPoint: .topLeading, endPoint: .bottomTrailing)))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(Palette.neuHighlight, lineWidth: 3)
                        .blur(radius: 3)
                        .offset(x: -2, y: -2)
                        .mask(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).fill(LinearGradient(colors: [.clear, .black], startPoint: .topLeading, endPoint: .bottomTrailing)))
                )
        )
    }
}

extension View {
    /// The look of a text field: pressed into the surface.
    ///
    ///     TextField("Full name", text: $name).appField()
    func appField() -> some View {
        self
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .neuInset(cornerRadius: Corner.small)
    }
}

/// A small pressed-in circle that holds an icon.
struct NeuWell<Content: View>: View {
    var size: CGFloat = 26
    @ViewBuilder var content: Content

    var body: some View {
        content
            .frame(width: size, height: size)
            .neuInset(cornerRadius: size / 2)
    }
}

/// A round raised button with an icon, used in the Home header.
struct NeuIconButton: View {
    let systemImage: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Palette.onSurface)
                .frame(width: 40, height: 40)
                .neuRaised(cornerRadius: 20, elevation: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// The filled, pill-shaped main button.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 18)
            .frame(minHeight: 40)
            .foregroundStyle(Palette.onPrimary)
            .background(Capsule().fill(Palette.primary))
            .opacity(enabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
    }
}

/// The outlined, pill-shaped secondary button.
struct OutlineButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 12)
            .frame(minHeight: 34)
            .foregroundStyle(Palette.primary)
            .background(Capsule().stroke(Palette.outline, lineWidth: 1))
            .contentShape(Capsule())
            .opacity(enabled ? (configuration.isPressed ? 0.6 : 1) : 0.4)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

extension ButtonStyle where Self == OutlineButtonStyle {
    static var outline: OutlineButtonStyle { OutlineButtonStyle() }
}
