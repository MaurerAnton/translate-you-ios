// SPDX-License-Identifier: GPL-3.0-only

import Foundation

/// Cache key uniquely identifying a translation request.
public struct TranslationCacheKey: Hashable, Sendable {
    public let engineName: String
    public let endpointURL: String
    public let model: String
    public let source: String
    public let target: String
    public let normalizedQuery: String

    public init(engineName: String, endpointURL: String, model: String = "", source: String?, target: String, query: String) {
        self.engineName = engineName
        self.endpointURL = endpointURL.lowercased()
        self.model = model.lowercased()
        self.source = (source ?? "auto").lowercased()
        self.target = target.lowercased()
        self.normalizedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Thread-safe LRU cache for translation results with configurable capacity and TTL.
public final class TranslationCache: @unchecked Sendable {
    private struct Entry {
        let value: Translation
        let storedAt: Date
    }

    private let capacity: Int
    private let ttl: TimeInterval
    private let lock = NSLock()
    private var storage: [TranslationCacheKey: Entry] = [:]
    private var lruOrder: [TranslationCacheKey] = []
    private var hitCount: Int = 0
    private var missCount: Int = 0

    public init(capacity: Int = 100, ttl: TimeInterval = 3600) {
        self.capacity = max(capacity, 1)
        self.ttl = max(ttl, 1)
    }

    public func value(for key: TranslationCacheKey, now: Date = Date()) -> Translation? {
        lock.lock()
        defer { lock.unlock() }
        guard let entry = storage[key] else {
            missCount += 1
            return nil
        }
        if now.timeIntervalSince(entry.storedAt) > ttl {
            storage.removeValue(forKey: key)
            lruOrder.removeAll { $0 == key }
            missCount += 1
            return nil
        }
        hitCount += 1
        lruOrder.removeAll { $0 == key }
        lruOrder.append(key)
        return entry.value
    }

    public func store(_ translation: Translation, for key: TranslationCacheKey, now: Date = Date()) {
        lock.lock()
        defer { lock.unlock() }
        storage[key] = Entry(value: translation, storedAt: now)
        lruOrder.removeAll { $0 == key }
        lruOrder.append(key)

        while lruOrder.count > capacity {
            let oldest = lruOrder.removeFirst()
            storage.removeValue(forKey: oldest)
        }
    }

    public func removeAll() {
        lock.lock()
        defer { lock.unlock() }
        storage.removeAll()
        lruOrder.removeAll()
    }

    public func invalidateEngine(_ engineName: String) {
        lock.lock()
        defer { lock.unlock() }
        let keysToRemove = storage.keys.filter { $0.engineName == engineName }
        for k in keysToRemove {
            storage.removeValue(forKey: k)
        }
        lruOrder.removeAll { $0.engineName == engineName }
    }

    public var count: Int {
        lock.lock()
        defer { lock.unlock() }
        return storage.count
    }

    public var statistics: (hits: Int, misses: Int, hitRate: Double) {
        lock.lock()
        defer { lock.unlock() }
        let total = hitCount + missCount
        let rate = total == 0 ? 0.0 : Double(hitCount) / Double(total)
        return (hitCount, missCount, rate)
    }
}

/// Cached translation wrapper around `TranslationViewModel` that respects simultaneous mode.
public final class CachedTranslationCoordinator: @unchecked Sendable {
    public let cache: TranslationCache

    public init(cache: TranslationCache = TranslationCache(capacity: 64)) {
        self.cache = cache
    }

    public func translate(
        engine: TranslationEngine,
        query: String,
        source: String?,
        target: String
    ) async throws -> Translation {
        let key = TranslationCacheKey(
            engineName: engine.name,
            endpointURL: engine.effectiveUrl,
            model: engine.effectiveModel,
            source: source,
            target: target,
            query: query
        )
        if let cached = cache.value(for: key) {
            return cached
        }
        let result = try await engine.translate(query: query, source: source, target: target)
        cache.store(result, for: key)
        return result
    }
}
