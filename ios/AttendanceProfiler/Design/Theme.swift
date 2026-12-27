import SwiftUI
import UIKit

// The same indigo and plum palette as the Android app (ui/theme/Theme.kt), in light and dark.
// Android 12+ can take its colours from the wallpaper; iOS has no equivalent, so iPhone always
// uses this brand palette.

extension Color {
    /// A colour that switches with light and dark mode.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

enum Palette {
    static let primary = Color(light: 0x4355B9, dark: 0xBAC3FF)
    static let onPrimary = Color(light: 0xFFFFFF, dark: 0x08218A)
    static let primaryContainer = Color(light: 0xDEE0FF, dark: 0x293CA0)
    static let onPrimaryContainer = Color(light: 0x00105C, dark: 0xDEE0FF)
    static let secondary = Color(light: 0x5B5D72, dark: 0xC3C5DD)
    static let secondaryContainer = Color(light: 0xE0E1F9, dark: 0x434659)
    static let onSecondaryContainer = Color(light: 0x181A2C, dark: 0xE0E1F9)
    static let tertiary = Color(light: 0x8E4585, dark: 0xFFABF0)
    static let tertiaryContainer = Color(light: 0xFFD7F5, dark: 0x722C6C)
    static let onTertiaryContainer = Color(light: 0x3A0037, dark: 0xFFD7F5)
    static let error = Color(light: 0xBA1A1A, dark: 0xFFB4AB)
    static let errorContainer = Color(light: 0xFFDAD6, dark: 0x93000A)
    static let onErrorContainer = Color(light: 0x410002, dark: 0xFFDAD6)
    static let background = Color(light: 0xFBF8FF, dark: 0x131318)
    static let onSurface = Color(light: 0x1B1B21, dark: 0xE4E1E9)
    static let onSurfaceVariant = Color(light: 0x46464F, dark: 0xC7C5D0)
    static let outline = Color(light: 0x777680, dark: 0x91909A)
    static let outlineVariant = Color(light: 0xC7C5D0, dark: 0x46464F)
    static let surfaceContainer = Color(light: 0xEFEDF4, dark: 0x1F1F25)
    static let surfaceContainerHighest = Color(light: 0xE4E1E9, dark: 0x35343A)

    // Status colours, the same everywhere: green confirmed or checked in, amber waiting.
    static let success = Color(light: 0x1B6C3A, dark: 0x8BD79F)
    static let successContainer = Color(light: 0xBDEFC8, dark: 0x005227)
    static let onSuccessContainer = Color(light: 0x00210C, dark: 0xBDEFC8)
    static let warning = Color(light: 0x7D5700, dark: 0xF5BE48)
    static let warningContainer = Color(light: 0xFFDEA8, dark: 0x5F4100)
    static let onWarningContainer = Color(light: 0x271900, dark: 0xFFDEA8)

    // The moulded (neumorphic) surface: cards are the colour of the backdrop, lit from the top left.
    static let neuSurface = Color(light: 0xF4F2FB, dark: 0x1D1D24)
    static let neuHighlight = Color(light: 0xFFFFFF, dark: 0x2E2E38)
    static let neuShadow = Color(light: 0xB9B6D3, dark: 0x06060A)
    static let backdropTop = Color(light: 0xDDE0FA, dark: 0x1A1C2E)
    static let backdropBottom = Color(light: 0xF8E4F5, dark: 0x21151F)

    /// A container and content colour for a person or event, picked by its name or id so the same
    /// thing always gets the same colour.
    static func accent(for key: String) -> (container: Color, content: Color) {
        var hash: UInt32 = 5381
        for byte in key.utf8 { hash = (hash &* 33) ^ UInt32(byte) }
        switch hash % 3 {
        case 0: return (primaryContainer, onPrimaryContainer)
        case 1: return (tertiaryContainer, onTertiaryContainer)
        default: return (secondaryContainer, onSecondaryContainer)
        }
    }
}

enum Corner {
    static let small: CGFloat = 12
    static let medium: CGFloat = 16
    static let large: CGFloat = 24
    static let extraLarge: CGFloat = 32
}

/// Light and dark follow the phone by default; Settings on the Home screen can pin either.
enum ThemeMode: String, CaseIterable, Identifiable {
    case auto, light, dark
    var id: String { rawValue }

    var label: String {
        switch self {
        case .auto: return "Auto"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var explanation: String {
        switch self {
        case .auto: return "Follows your phone's light or dark setting."
        case .light: return "Always light, whatever your phone is set to."
        case .dark: return "Always dark, whatever your phone is set to."
        }
    }

    /// nil lets the phone decide.
    var colorScheme: ColorScheme? {
        switch self {
        case .auto: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    static let storageKey = "appearance.mode"
}
