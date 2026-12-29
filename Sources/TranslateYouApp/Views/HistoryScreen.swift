// SPDX-License-Identifier: GPL-3.0-only

import SwiftUI
import TranslateYouCore

/// History and Favorites screen matching upstream `HistoryScreen.kt` and `HistoryRow.kt`.
struct HistoryScreen: View {
    @ObservedObject var viewModel: HistoryViewModel
    @ObservedObject var translationViewModel: TranslationViewModel
    let palette: TranslatePalette
    let onSelectItem: (HistoryItem) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var showClearConfirmation = false
    @State private var showImportSheet = false
    @State private var importText = ""
    @State private var statusBanner: String?
    @State private var detailItem: HistoryItem?

    private var isFavorites: Bool { viewModel.itemType == .favorite }
    private var screenTitle: String { isFavorites ? "Favorites" : "History" }

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                searchBar

                if let statusBanner {
                    HStack {
                        Text(statusBanner)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(palette.primary)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(palette.primaryContainer)
                }

                if viewModel.filteredItems.isEmpty {
                    EmptyStateView(
                        iconName: isFavorites ? "heart" : "clock",
                        title: "Nothing here.",
                        palette: palette
                    )
                } else {
                    List {
                        ForEach(viewModel.filteredItems) { item in
                            historyRow(item)
                                .listRowBackground(palette.surfaceElevated)
                        }
                        .onDelete { offsets in
                            for index in offsets {
                                let item = viewModel.filteredItems[index]
                                viewModel.deleteItem(item)
                            }
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
        }
        .navigationBarHidden(true)
        .confirmationDialog(
            isFavorites ? "Clear favorites" : "Clear history",
            isPresented: $showClearConfirmation,
            titleVisibility: .visible
        ) {
            Button("Clear", role: .destructive) {
                viewModel.clearItems()
            }
            .accessibilityIdentifier("confirm-clear-button")
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This can't be undone. Are you sure that you want to proceed?")
        }
        .sheet(isPresented: $showImportSheet) {
            importSheet
        }
        .alert(item: $detailItem) { item in
            Alert(
                title: Text("\(item.sourceLanguageName) -> \(item.targetLanguageName)"),
                message: Text("\(item.insertedText)\n\n\(item.translatedText)"),
                primaryButton: .default(Text("Open")) {
                    onSelectItem(item)
                },
                secondaryButton: .cancel()
            )
        }
    }

    private var topBar: some View {
        HStack(spacing: 6) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 36, height: 36)
            }
            .accessibilityLabel("Back")
            .accessibilityIdentifier("history-back-button")

            Text(screenTitle)
                .font(.title3.weight(.bold))
                .foregroundStyle(palette.onBackground)
                .accessibilityIdentifier("history-title-label")

            Spacer()

            Button {
                showImportSheet = true
            } label: {
                Image(systemName: "square.and.arrow.down")
                    .font(.system(size: 17))
                    .frame(width: 36, height: 36)
            }
            .accessibilityLabel("Import")
            .accessibilityIdentifier("history-import-button")

            ShareLink(item: viewModel.exportAnkiText()) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 17))
                    .frame(width: 36, height: 36)
            }
            .accessibilityLabel("Export (compatible with Anki)")
            .accessibilityIdentifier("history-export-button")

            Button {
                showClearConfirmation = true
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 17))
                    .frame(width: 36, height: 36)
            }
            .accessibilityLabel(isFavorites ? "Clear favorites" : "Clear history")
            .accessibilityIdentifier("history-clear-button")
        }
        .foregroundStyle(palette.onBackground)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(palette.surface)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(palette.onSurfaceVariant)
            TextField("Search", text: $viewModel.searchQuery)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .accessibilityIdentifier("history-search-field")
            if !viewModel.searchQuery.isEmpty {
                Button {
                    viewModel.searchQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(palette.onSurfaceVariant)
                }
            }
        }
        .padding(9)
        .background(palette.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func historyRow(_ item: HistoryItem) -> some View {
        let compact = viewModel.preferences.compactHistory
        let maxLines = compact ? 3 : 20

        return Button {
            if compact {
                detailItem = item
            } else {
                onSelectItem(item)
            }
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                Text(item.languagePairHeader)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.primary)
                Text(item.translatedText)
                    .font(.body.weight(.medium))
                    .foregroundStyle(palette.onBackground)
                    .lineLimit(maxLines)
                Text(item.insertedText)
                    .font(.subheadline)
                    .foregroundStyle(palette.onSurfaceVariant)
                    .lineLimit(maxLines)
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("history-row-\(item.id)")
    }

    private var importSheet: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Paste semicolon-delimited or tab-delimited Anki lines (front;back):")
                    .font(.subheadline)
                    .foregroundStyle(palette.onSurfaceVariant)
                TextEditor(text: $importText)
                    .font(.body.monospaced())
                    .padding(8)
                    .background(palette.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(palette.divider, lineWidth: 0.8)
                    )
                    .accessibilityIdentifier("import-anki-text-editor")
                Button {
                    let count = viewModel.importAnkiText(importText)
                    statusBanner = "Imported \(count) entries"
                    importText = ""
                    showImportSheet = false
                } label: {
                    Text("Import")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(palette.primary)
                        .foregroundStyle(palette.onPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .accessibilityIdentifier("confirm-import-button")
            }
            .padding(16)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("Import")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        showImportSheet = false
                    }
                }
            }
        }
        .preferredColorScheme(palette.isDark ? .dark : .light)
    }
}
