// SPDX-License-Identifier: GPL-3.0-only

import SwiftUI
import TranslateYouCore

/// Reusable icon button with accessibility identifier for deterministic XCUITest selection.
public struct ActionIconButton: View {
    public let systemImage: String
    public let accessibilityLabel: String
    public let accessibilityId: String
    public let tint: Color
    public let action: () -> Void

    public init(
        systemImage: String,
        accessibilityLabel: String,
        accessibilityId: String,
        tint: Color = .primary,
        action: @escaping () -> Void
    ) {
        self.systemImage = systemImage
        self.accessibilityLabel = accessibilityLabel
        self.accessibilityId = accessibilityId
        self.tint = tint
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .medium))
                .frame(width: 38, height: 38)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier(accessibilityId)
        .tint(tint)
    }
}

/// Section category header matching upstream `SettingsCategory`.
public struct SettingsCategoryHeader: View {
    public let title: String
    public let palette: TranslatePalette

    public init(title: String, palette: TranslatePalette) {
        self.title = title
        self.palette = palette
    }

    public var body: some View {
        Text(title.uppercased())
            .font(.caption.weight(.bold))
            .tracking(0.8)
            .foregroundStyle(palette.primary)
            .padding(.horizontal, 16)
            .padding(.top, 18)
            .padding(.bottom, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Card container used for Settings / About / Additional Info groups.
public struct SectionCard<Content: View>: View {
    public let palette: TranslatePalette
    public let content: () -> Content

    public init(palette: TranslatePalette, @ViewBuilder content: @escaping () -> Content) {
        self.palette = palette
        self.content = content
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .background(palette.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(palette.divider, lineWidth: 0.5)
        )
        .padding(.horizontal, 12)
    }
}

/// Settings preference row with title, optional summary, and trailing accessory.
public struct PreferenceRow<Trailing: View>: View {
    public let title: String
    public let summary: String?
    public let palette: TranslatePalette
    public let trailing: () -> Trailing
    public let action: (() -> Void)?

    public init(
        title: String,
        summary: String? = nil,
        palette: TranslatePalette,
        action: (() -> Void)? = nil,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.title = title
        self.summary = summary
        self.palette = palette
        self.action = action
        self.trailing = trailing
    }

    public var body: some View {
        Group {
            if let action {
                Button(action: action) {
                    rowContent
                }
                .buttonStyle(.plain)
            } else {
                rowContent
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var rowContent: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.body)
                    .foregroundStyle(palette.onBackground)
                if let summary, !summary.isEmpty {
                    Text(summary)
                        .font(.caption)
                        .foregroundStyle(palette.onSurfaceVariant)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            trailing()
        }
        .contentShape(Rectangle())
    }
}

public extension PreferenceRow where Trailing == EmptyView {
    init(
        title: String,
        summary: String? = nil,
        palette: TranslatePalette,
        action: (() -> Void)? = nil
    ) {
        self.init(title: title, summary: summary, palette: palette, action: action) {
            EmptyView()
        }
    }
}

/// Switch preference row matching upstream `SwitchPreference`.
public struct SwitchPreferenceRow: View {
    public let title: String
    public let summary: String?
    public let isOn: Binding<Bool>
    public let palette: TranslatePalette
    public let accessibilityId: String

    public init(
        title: String,
        summary: String? = nil,
        isOn: Binding<Bool>,
        palette: TranslatePalette,
        accessibilityId: String
    ) {
        self.title = title
        self.summary = summary
        self.isOn = isOn
        self.palette = palette
        self.accessibilityId = accessibilityId
    }

    public var body: some View {
        PreferenceRow(title: title, summary: summary, palette: palette) {
            Toggle(isOn: isOn) {
                EmptyView()
            }
                .labelsHidden()
                .tint(palette.primary)
                .accessibilityIdentifier(accessibilityId)
        }
    }
}

/// Text field preference row matching upstream `EditTextPreference`.
public struct EditPreferenceRow: View {
    public let title: String
    public let placeholder: String
    @Binding public var text: String
    public let isSecure: Bool
    public let palette: TranslatePalette
    public let accessibilityId: String

    public init(
        title: String,
        placeholder: String,
        text: Binding<String>,
        isSecure: Bool = false,
        palette: TranslatePalette,
        accessibilityId: String
    ) {
        self.title = title
        self.placeholder = placeholder
        self._text = text
        self.isSecure = isSecure
        self.palette = palette
        self.accessibilityId = accessibilityId
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.onSurfaceVariant)
            Group {
                if isSecure {
                    SecureField(placeholder, text: $text)
                } else {
                    TextField(placeholder, text: $text)
                }
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled(true)
            .font(.subheadline)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(palette.divider, lineWidth: 0.8)
            )
            .accessibilityIdentifier(accessibilityId)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}

/// Badge pill styled after Material 3 Badge.
public struct PillBadge: View {
    public let text: String
    public let foreground: Color
    public let background: Color

    public init(text: String, foreground: Color, background: Color) {
        self.text = text
        self.foreground = foreground
        self.background = background
    }

    public var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(foreground)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(background)
            .clipShape(Capsule())
    }
}

/// Empty-state placeholder matching upstream `Nothing here.`.
public struct EmptyStateView: View {
    public let iconName: String
    public let title: String
    public let palette: TranslatePalette

    public init(iconName: String, title: String, palette: TranslatePalette) {
        self.iconName = iconName
        self.title = title
        self.palette = palette
    }

    public var body: some View {
        VStack(spacing: 14) {
            Image(systemName: iconName)
                .font(.system(size: 54, weight: .light))
                .foregroundStyle(palette.onSurfaceVariant.opacity(0.7))
            Text(title)
                .font(.title3.weight(.medium))
                .foregroundStyle(palette.onSurfaceVariant)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(32)
        .accessibilityIdentifier("empty-state-view")
    }
}
