// SPDX-License-Identifier: GPL-3.0-only

import Foundation
import Combine

/// History & Favorites ViewModel ported from upstream `HistoryModel.kt` + `HistoryScreen.kt`.
@MainActor
public final class HistoryViewModel: ObservableObject {
    public let store: HistoryStore
    public let itemType: HistoryItemType

    @Published public var items: [HistoryItem] = []
    @Published public var searchQuery: String = ""

    public var preferences: PreferencesStore { store.preferences }

    public init(store: HistoryStore, itemType: HistoryItemType) {
        self.store = store
        self.itemType = itemType
        fetchItems()
    }

    public var filteredItems: [HistoryItem] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return items }
        return items.filter {
            $0.insertedText.lowercased().contains(q) ||
                $0.translatedText.lowercased().contains(q)
        }
    }

    public func fetchItems() {
        items = store.getAllNewestFirst(type: itemType)
    }

    public func clearItems() {
        items = []
        store.deleteAll(type: itemType)
    }

    public func deleteItem(_ item: HistoryItem) {
        items.removeAll { $0.id == item.id }
        store.delete(item)
    }

    public func exportAnkiText() -> String {
        store.exportAnkiText(type: itemType)
    }

    @discardableResult
    public func importAnkiText(_ raw: String) -> Int {
        let count = store.importAnkiText(raw, type: itemType)
        fetchItems()
        return count
    }
}
