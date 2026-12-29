// SPDX-License-Identifier: GPL-3.0-only

import Foundation

/// Persistent store for translation History, Favorites, and Bookmarked Languages.
/// Matches upstream `HistoryDao` + `LanguageBookmarksDao` + Anki-compatible text export.
public final class HistoryStore: @unchecked Sendable {
    public let preferences: PreferencesStore
    private let directoryURL: URL
    private let historyFileURL: URL
    private let bookmarksFileURL: URL
    private let lock = NSLock()

    private var cachedHistory: [HistoryItem] = []
    private var cachedBookmarks: [DbLanguage] = []
    private var loaded: Bool = false

    public init(directoryURL: URL? = nil, preferences: PreferencesStore? = nil) {
        self.preferences = preferences ?? PreferencesStore()
        let baseDir: URL
        if let directoryURL {
            baseDir = directoryURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            baseDir = appSupport.appendingPathComponent("TranslateYou", isDirectory: true)
        }
        self.directoryURL = baseDir
        self.historyFileURL = baseDir.appendingPathComponent("history.json")
        self.bookmarksFileURL = baseDir.appendingPathComponent("bookmarks.json")
    }

    private func ensureLoadedLocked() {
        guard !loaded else { return }
        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: historyFileURL),
           let decoded = try? JSONDecoder().decode([HistoryItem].self, from: data) {
            cachedHistory = decoded
        } else {
            cachedHistory = []
        }
        if let data = try? Data(contentsOf: bookmarksFileURL),
           let decoded = try? JSONDecoder().decode([DbLanguage].self, from: data) {
            cachedBookmarks = decoded
        } else {
            cachedBookmarks = []
        }
        loaded = true
    }

    private func persistHistoryLocked() {
        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(cachedHistory) {
            try? data.write(to: historyFileURL, options: .atomic)
        }
    }

    private func persistBookmarksLocked() {
        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(cachedBookmarks) {
            try? data.write(to: bookmarksFileURL, options: .atomic)
        }
    }

    // MARK: - History & Favorites

    /// Returns items for the requested type in insertion order (matching `HistoryDao.getAll`).
    public func getAll(type: HistoryItemType) -> [HistoryItem] {
        lock.lock()
        defer { lock.unlock() }
        ensureLoadedLocked()
        return cachedHistory.filter { $0.itemType == type }
    }

    /// Returns items for the requested type reversed (newest first), matching `HistoryModel.fetchItems`.
    public func getAllNewestFirst(type: HistoryItemType) -> [HistoryItem] {
        Array(getAll(type: type).reversed())
    }

    /// Checks whether a similar entry already exists matching upstream `existsSimilar`.
    public func existsSimilar(
        insertedText: String,
        sourceLanguageCode: String,
        targetLanguageCode: String,
        itemType: HistoryItemType
    ) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        ensureLoadedLocked()
        let needle = insertedText.lowercased()
        return cachedHistory.contains { item in
            item.itemType == itemType &&
                item.insertedText.lowercased() == needle &&
                item.sourceLanguageCode.caseInsensitiveCompare(sourceLanguageCode) == .orderedSame &&
                item.targetLanguageCode.caseInsensitiveCompare(targetLanguageCode) == .orderedSame
        }
    }

    /// Inserts a new history or favorite item and returns the saved item with assigned ID.
    @discardableResult
    public func insert(_ item: HistoryItem) -> HistoryItem {
        lock.lock()
        defer { lock.unlock() }
        ensureLoadedLocked()
        let nextId = (cachedHistory.map(\.id).max() ?? 0) + 1
        var copy = item
        if copy.id <= 0 {
            copy.id = nextId
        }
        cachedHistory.append(copy)
        persistHistoryLocked()
        return copy
    }

    /// Inserts an item unless `skipSimilar` is true and an equivalent entry already exists.
    @discardableResult
    public func insertIfAllowed(_ item: HistoryItem, skipSimilar: Bool) -> HistoryItem? {
        lock.lock()
        defer { lock.unlock() }
        ensureLoadedLocked()
        if skipSimilar {
            let needle = item.insertedText.lowercased()
            let exists = cachedHistory.contains { existing in
                existing.itemType == item.itemType &&
                    existing.insertedText.lowercased() == needle &&
                    existing.sourceLanguageCode.caseInsensitiveCompare(item.sourceLanguageCode) == .orderedSame &&
                    existing.targetLanguageCode.caseInsensitiveCompare(item.targetLanguageCode) == .orderedSame
            }
            if exists {
                return nil
            }
        }
        let nextId = (cachedHistory.map(\.id).max() ?? 0) + 1
        var copy = item
        if copy.id <= 0 {
            copy.id = nextId
        }
        cachedHistory.append(copy)
        persistHistoryLocked()
        return copy
    }

    /// Deletes a specific item by ID or value.
    public func delete(_ item: HistoryItem) {
        lock.lock()
        defer { lock.unlock() }
        ensureLoadedLocked()
        cachedHistory.removeAll { $0.id == item.id }
        persistHistoryLocked()
    }

    /// Deletes all items of the given type.
    public func deleteAll(type: HistoryItemType) {
        lock.lock()
        defer { lock.unlock() }
        ensureLoadedLocked()
        cachedHistory.removeAll { $0.itemType == type }
        persistHistoryLocked()
    }

    /// Searches items of the given type matching inserted or translated text (case-insensitive).
    public func search(query: String, type: HistoryItemType) -> [HistoryItem] {
        let items = getAllNewestFirst(type: type)
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return items }
        return items.filter {
            $0.insertedText.lowercased().contains(trimmed) ||
                $0.translatedText.lowercased().contains(trimmed)
        }
    }

    // MARK: - Anki-compatible Export / Import

    /// Exports items as semicolon-delimited Anki-compatible text file matching upstream `HistoryScreen`.
    public func exportAnkiText(type: HistoryItemType) -> String {
        let items = getAll(type: type)
        return items.map { item in
            "\(HistoryStore.quoteCSVCell(item.insertedText));\(HistoryStore.quoteCSVCell(item.translatedText))"
        }.joined(separator: "\n")
    }

    /// Imports Anki-compatible semicolon-delimited or tab-delimited lines into history/favorites.
    @discardableResult
    public func importAnkiText(_ raw: String, type: HistoryItemType = .history) -> Int {
        let rows = HistoryStore.parseDelimitedRows(raw)
        var importedCount = 0
        for row in rows where row.count >= 2 {
            let front = row[0].trimmingCharacters(in: .whitespacesAndNewlines)
            let back = row[1].trimmingCharacters(in: .whitespacesAndNewlines)
            guard !front.isEmpty || !back.isEmpty else { continue }
            let item = HistoryItem(
                sourceLanguageName: Language.auto.name,
                sourceLanguageCode: Language.auto.code,
                targetLanguageName: Language.english.name,
                targetLanguageCode: Language.english.code,
                insertedText: front,
                translatedText: back,
                itemType: type
            )
            let saved = insertIfAllowed(item, skipSimilar: true)
            if saved != nil {
                importedCount += 1
            }
        }
        return importedCount
    }

    public static func quoteCSVCell(_ value: String) -> String {
        if value.contains(";") || value.contains("\"") || value.contains("\n") || value.contains(",") {
            let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(escaped)\""
        }
        return value
    }

    public static func parseDelimitedRows(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var currentRow: [String] = []
        var currentField = ""
        var inQuotes = false
        let chars = Array(text)
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            if inQuotes {
                if ch == "\"" {
                    if i + 1 < chars.count && chars[i + 1] == "\"" {
                        currentField.append("\"")
                        i += 1
                    } else {
                        inQuotes = false
                    }
                } else {
                    currentField.append(ch)
                }
            } else {
                if ch == "\"" {
                    inQuotes = true
                } else if ch == ";" || ch == "\t" {
                    currentRow.append(currentField)
                    currentField = ""
                } else if ch == "\n" {
                    currentRow.append(currentField)
                    currentField = ""
                    rows.append(currentRow)
                    currentRow = []
                } else if ch == "\r" {
                    // skip carriage return
                } else {
                    currentField.append(ch)
                }
            }
            i += 1
        }
        if !currentField.isEmpty || !currentRow.isEmpty {
            currentRow.append(currentField)
            rows.append(currentRow)
        }
        return rows
    }

    // MARK: - Bookmarked Languages

    public func getAllBookmarks() -> [DbLanguage] {
        lock.lock()
        defer { lock.unlock() }
        ensureLoadedLocked()
        return cachedBookmarks
    }

    public func saveBookmark(_ language: Language) {
        lock.lock()
        defer { lock.unlock() }
        ensureLoadedLocked()
        let entry = DbLanguage(language: language)
        if !cachedBookmarks.contains(entry) {
            cachedBookmarks.append(entry)
            persistBookmarksLocked()
        }
    }

    public func deleteBookmark(_ language: Language) {
        lock.lock()
        defer { lock.unlock() }
        ensureLoadedLocked()
        let entry = DbLanguage(language: language)
        cachedBookmarks.removeAll { $0 == entry }
        persistBookmarksLocked()
    }

    public func deleteAllBookmarks() {
        lock.lock()
        defer { lock.unlock() }
        ensureLoadedLocked()
        cachedBookmarks.removeAll()
        persistBookmarksLocked()
    }

    public func isBookmarked(_ language: Language) -> Bool {
        getAllBookmarks().contains { $0 == DbLanguage(language: language) }
    }
}
