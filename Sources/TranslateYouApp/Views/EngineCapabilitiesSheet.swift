// SPDX-License-Identifier: GPL-3.0-only

import SwiftUI
import UIKit
import TranslateYouCore

/// Engine catalog and capability overview screen, grouping Open Source and Proprietary engines
/// matching upstream README categories and engine metadata.
struct EngineCapabilitiesSheet: View {
    let engines: [TranslationEngine]
    let selectedEngineName: String
    let palette: TranslatePalette
    let onSelect: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var searchQuery = ""

    private var filteredEngines: [TranslationEngine] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return engines }
        return engines.filter {
            $0.name.lowercased().contains(q) || $0.defaultUrl.lowercased().contains(q)
        }
    }

    private var openSourceEngines: [TranslationEngine] {
        filteredEngines.filter { EngineCapabilitySummary.category(for: $0.name) == .openSource }
    }

    private var proprietaryEngines: [TranslationEngine] {
        filteredEngines.filter { EngineCapabilitySummary.category(for: $0.name) == .proprietary }
    }

    var body: some View {
        NavigationView {
            ZStack {
                palette.background.ignoresSafeArea()
                VStack(spacing: 0) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(palette.onSurfaceVariant)
                        TextField("Search engines", text: $searchQuery)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled(true)
                            .accessibilityIdentifier("engine-capabilities-search-field")
                    }
                    .padding(10)
                    .background(palette.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            engineGroup(title: "Open Source / Self-hostable", items: openSourceEngines)
                            engineGroup(title: "Proprietary", items: proprietaryEngines)
                        }
                        .padding(.bottom, 24)
                    }
                }
            }
            .navigationTitle("All Engines")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") { dismiss() }
                        .accessibilityIdentifier("engine-capabilities-close-button")
                }
            }
        }
        .preferredColorScheme(palette.isDark ? .dark : .light)
    }

    @ViewBuilder
    private func engineGroup(title: String, items: [TranslationEngine]) -> some View {
        if !items.isEmpty {
            SettingsCategoryHeader(title: title, palette: palette)
            VStack(spacing: 10) {
                ForEach(items, id: \.name) { engine in
                    let summary = EngineCapabilitySummary(engine: engine)
                    let isSelected = engine.name == selectedEngineName
                    Button {
                        onSelect(engine.name)
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(summary.name)
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(palette.onBackground)
                                Spacer()
                                if isSelected {
                                    PillBadge(
                                        text: "Active",
                                        foreground: palette.onPrimary,
                                        background: palette.primary
                                    )
                                }
                            }
                            Text(summary.defaultUrl)
                                .font(.caption.monospaced())
                                .foregroundStyle(palette.onSurfaceVariant)
                                .lineLimit(1)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(summary.capabilityBadges, id: \.self) { badge in
                                        PillBadge(
                                            text: badge,
                                            foreground: palette.primary,
                                            background: palette.primaryContainer
                                        )
                                    }
                                }
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(palette.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(isSelected ? palette.primary : palette.divider, lineWidth: isSelected ? 1.5 : 0.5)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("engine-capability-card-\(engine.name)")
                    .padding(.horizontal, 14)
                }
            }
        }
    }
}

/// Clipboard / Share URL intent banner shown when the app receives a `translate://` link.
struct SharedIntentBanner: View {
    let text: String
    let palette: TranslatePalette
    let onTranslate: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "square.and.arrow.down.on.square")
                .foregroundStyle(palette.primary)
            VStack(alignment: .leading, spacing: 2) {
                Text("Shared text received")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.primary)
                Text(text)
                    .font(.footnote)
                    .foregroundStyle(palette.onBackground)
                    .lineLimit(1)
            }
            Spacer()
            Button("Translate") {
                onTranslate()
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(palette.onPrimary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(palette.primary)
            .clipShape(Capsule())
            .accessibilityIdentifier("shared-intent-translate-button")

            Button {
                onDismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(palette.onSurfaceVariant)
            }
            .accessibilityIdentifier("shared-intent-dismiss-button")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(palette.primaryContainer)
    }
}
