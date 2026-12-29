// SPDX-License-Identifier: GPL-3.0-only

import SwiftUI
import TranslateYouCore

/// Fullscreen searchable language picker matching upstream `LanguageSelector.kt`.
struct LanguageSelectorView: View {
    let title: String
    let availableLanguages: [Language]
    let selectedLanguage: Language
    let autoLanguageEnabled: Bool
    let bookmarkedLanguages: [Language]
    let palette: TranslatePalette
    let onSelect: (Language) -> Void
    let onToggleBookmark: (Language) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var searchQuery = ""

    private var filteredBookmarks: [Language] {
        bookmarkedLanguages.filter(matchesQuery)
    }

    private var filteredAllLanguages: [Language] {
        availableLanguages.filter(matchesQuery)
    }

    private func matchesQuery(_ language: Language) -> Bool {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return true }
        return language.name.lowercased().contains(q) || language.code.lowercased().contains(q)
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(palette.onSurfaceVariant)
                    TextField("Search", text: $searchQuery)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .accessibilityIdentifier("language-search-field")
                    if !searchQuery.isEmpty {
                        Button {
                            searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(palette.onSurfaceVariant)
                        }
                    }
                }
                .padding(10)
                .background(palette.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(palette.divider, lineWidth: 0.8)
                )
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                List {
                    if autoLanguageEnabled && searchQuery.isEmpty {
                        Section {
                            languageRow(Language.auto, idPrefix: "auto-language-row")
                        }
                    }

                    if !filteredBookmarks.isEmpty {
                        Section(header: Text("FAVORITES").foregroundStyle(palette.primary)) {
                            ForEach(filteredBookmarks) { lang in
                                languageRow(lang, idPrefix: "favorite-language-row")
                            }
                        }
                    }

                    Section(header: Text("ALL LANGUAGES").foregroundStyle(palette.primary)) {
                        if filteredAllLanguages.isEmpty {
                            Text("Nothing here.")
                                .foregroundStyle(palette.onSurfaceVariant)
                        } else {
                            ForEach(filteredAllLanguages) { lang in
                                languageRow(lang, idPrefix: "all-language-row")
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }
            .background(palette.background.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                    }
                    .accessibilityLabel("Back")
                    .accessibilityIdentifier("language-selector-close-button")
                }
            }
        }
        .preferredColorScheme(palette.isDark ? .dark : .light)
    }

    private func languageRow(_ language: Language, idPrefix: String) -> some View {
        let isSelected = language == selectedLanguage
        let isPinned = bookmarkedLanguages.contains(language)

        return HStack(spacing: 10) {
            Button {
                onSelect(language)
                dismiss()
            } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(language.name)
                            .font(.body.weight(isSelected ? .semibold : .regular))
                            .foregroundStyle(isSelected ? palette.primary : palette.onBackground)
                        if !language.code.isEmpty {
                            Text(language.code)
                                .font(.caption)
                                .foregroundStyle(palette.onSurfaceVariant)
                        }
                    }
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(palette.primary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("\(idPrefix)-\(language.code.isEmpty ? "auto" : language.code)")

            if !language.code.isEmpty {
                Button {
                    onToggleBookmark(language)
                } label: {
                    Image(systemName: isPinned ? "star.fill" : "star")
                        .foregroundStyle(isPinned ? palette.warning : palette.onSurfaceVariant)
                        .frame(width: 30, height: 30)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isPinned ? "Unpin \(language.name)" : "Pin \(language.name)")
                .accessibilityIdentifier("pin-language-\(language.code)")
            }
        }
    }
}
