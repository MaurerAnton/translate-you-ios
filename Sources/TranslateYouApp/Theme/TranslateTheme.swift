// SPDX-License-Identifier: GPL-3.0-only

import SwiftUI
import UIKit
import TranslateYouCore

/// Complete Material You-inspired color palette derived from accent hex and theme mode.
public struct TranslatePalette {
    public let background: Color
    public let surface: Color
    public let surfaceElevated: Color
    public let primary: Color
    public let primaryContainer: Color
    public let onPrimary: Color
    public let tertiary: Color
    public let tertiaryContainer: Color
    public let onBackground: Color
    public let onSurfaceVariant: Color
    public let divider: Color
    public let error: Color
    public let warning: Color
    public let isDark: Bool

    public static func resolve(themeMode: ThemeMode, accentHex: String, systemColorScheme: ColorScheme) -> TranslatePalette {
        let dark: Bool
        switch themeMode {
        case .auto:
            dark = systemColorScheme == .dark
        case .light:
            dark = false
        case .dark, .black:
            dark = true
        }

        let isPureBlack = (themeMode == .black)
        let accent = Color(hex: accentHex) ?? Color(red: 0.0, green: 0.533, blue: 0.667)

        let background: Color = {
            if isPureBlack { return .black }
            return dark ? Color(red: 0.071, green: 0.086, blue: 0.118) : Color(red: 0.955, green: 0.965, blue: 0.980)
        }()

        let surface: Color = {
            if isPureBlack { return .black }
            return dark ? Color(red: 0.105, green: 0.122, blue: 0.157) : .white
        }()

        let surfaceElevated: Color = {
            if isPureBlack { return Color(red: 0.075, green: 0.075, blue: 0.075) }
            return dark ? Color(red: 0.145, green: 0.165, blue: 0.205) : Color(red: 0.985, green: 0.990, blue: 1.0)
        }()

        let onBackground: Color = dark ? Color(red: 0.92, green: 0.93, blue: 0.95) : Color(red: 0.08, green: 0.09, blue: 0.12)
        let onSurfaceVariant: Color = dark ? Color(red: 0.65, green: 0.69, blue: 0.75) : Color(red: 0.36, green: 0.39, blue: 0.45)
        let divider: Color = dark ? Color.white.opacity(0.14) : Color.black.opacity(0.10)

        return TranslatePalette(
            background: background,
            surface: surface,
            surfaceElevated: surfaceElevated,
            primary: accent,
            primaryContainer: accent.opacity(dark ? 0.28 : 0.14),
            onPrimary: .white,
            tertiary: dark ? Color(red: 0.72, green: 0.86, blue: 0.98) : Color(red: 0.11, green: 0.37, blue: 0.52),
            tertiaryContainer: dark ? Color(red: 0.16, green: 0.28, blue: 0.38) : Color(red: 0.84, green: 0.92, blue: 0.98),
            onBackground: onBackground,
            onSurfaceVariant: onSurfaceVariant,
            divider: divider,
            error: dark ? Color(red: 0.96, green: 0.46, blue: 0.46) : Color(red: 0.75, green: 0.12, blue: 0.12),
            warning: Color(red: 0.90, green: 0.58, blue: 0.10),
            isDark: dark
        )
    }
}

public extension Color {
    init?(hex: String) {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        }
        guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else {
            return nil
        }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}

public struct TranslateThemeModifier: ViewModifier {
    let themeMode: ThemeMode
    let accentHex: String
    @Environment(\.colorScheme) private var systemScheme

    public func body(content: Content) -> some View {
        let palette = TranslatePalette.resolve(themeMode: themeMode, accentHex: accentHex, systemColorScheme: systemScheme)
        content
            .tint(palette.primary)
            .preferredColorScheme(preferredScheme)
    }

    private var preferredScheme: ColorScheme? {
        switch themeMode {
        case .auto: return nil
        case .light: return .light
        case .dark, .black: return .dark
        }
    }
}

public extension View {
    func applyTranslateTheme(themeMode: ThemeMode, accentHex: String) -> some View {
        modifier(TranslateThemeModifier(themeMode: themeMode, accentHex: accentHex))
    }
}
