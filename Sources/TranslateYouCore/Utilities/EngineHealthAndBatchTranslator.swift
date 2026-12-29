// SPDX-License-Identifier: GPL-3.0-only

import Foundation

/// Result of probing an engine endpoint's availability and latency.
public struct EngineDiagnosticResult: Identifiable, Hashable, Sendable {
    public var id: String { engineName }
    public let engineName: String
    public let endpointURL: String
    public let isReachable: Bool
    public let languageCount: Int
    public let latencyMilliseconds: Int
    public let failureReason: String?

    public init(
        engineName: String,
        endpointURL: String,
        isReachable: Bool,
        languageCount: Int,
        latencyMilliseconds: Int,
        failureReason: String? = nil
    ) {
        self.engineName = engineName
        self.endpointURL = endpointURL
        self.isReachable = isReachable
        self.languageCount = languageCount
        self.latencyMilliseconds = latencyMilliseconds
        self.failureReason = failureReason
    }
}

/// Probes translation engines for reachability, supported language count, and latency.
public final class EngineHealthChecker: Sendable {
    public init() {}

    public func check(engine: TranslationEngine) async -> EngineDiagnosticResult {
        let start = Date()
        let endpoint = engine.effectiveUrl
        do {
            let langs = try await engine.getLanguages()
            let elapsed = max(Int(Date().timeIntervalSince(start) * 1000), 0)
            return EngineDiagnosticResult(
                engineName: engine.name,
                endpointURL: endpoint,
                isReachable: true,
                languageCount: langs.count,
                latencyMilliseconds: elapsed,
                failureReason: nil
            )
        } catch {
            let elapsed = max(Int(Date().timeIntervalSince(start) * 1000), 0)
            return EngineDiagnosticResult(
                engineName: engine.name,
                endpointURL: endpoint,
                isReachable: false,
                languageCount: 0,
                latencyMilliseconds: elapsed,
                failureReason: error.localizedDescription
            )
        }
    }

    public func checkAll(
        engines: [TranslationEngine],
        progress: (@Sendable (EngineDiagnosticResult) -> Void)? = nil
    ) async -> [EngineDiagnosticResult] {
        var results: [EngineDiagnosticResult] = []
        for engine in engines {
            let res = await check(engine: engine)
            results.append(res)
            progress?(res)
        }
        return results
    }
}

/// Text chunking strategy for long documents exceeding single-request engine limits.
public struct TextChunk: Hashable, Sendable {
    public let index: Int
    public let text: String
    public let isParagraphEnd: Bool

    public init(index: Int, text: String, isParagraphEnd: Bool) {
        self.index = index
        self.text = text
        self.isParagraphEnd = isParagraphEnd
    }
}

/// Splits long text into sentence/paragraph chunks while preserving delimiters, enabling
/// translation of large documents through character-limited engines.
public enum TextChunker {
    public static func split(_ text: String, maxChunkLength: Int = 450) -> [TextChunk] {
        guard text.count > maxChunkLength else {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return [] }
            return [TextChunk(index: 0, text: trimmed, isParagraphEnd: true)]
        }

        var chunks: [TextChunk] = []
        let paragraphs = text.components(separatedBy: "\n")
        var current = ""
        var isParagraphBoundary = false

        func flush() {
            let trimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                current = ""
                isParagraphBoundary = false
                return
            }
            chunks.append(TextChunk(index: chunks.count, text: trimmed, isParagraphEnd: isParagraphBoundary))
            current = ""
            isParagraphBoundary = false
        }

        for (pIdx, paragraph) in paragraphs.enumerated() {
            let isLastParagraph = pIdx == paragraphs.count - 1
            if paragraph.count > maxChunkLength {
                flush()
                let sentences = splitSentences(paragraph)
                for sentence in sentences {
                    if current.count + sentence.count + 1 > maxChunkLength && !current.isEmpty {
                        flush()
                    }
                    if !current.isEmpty {
                        current += " "
                    }
                    current += sentence
                }
                isParagraphBoundary = !isLastParagraph
                if isParagraphBoundary {
                    flush()
                }
            } else {
                if current.count + paragraph.count + 1 > maxChunkLength && !current.isEmpty {
                    flush()
                }
                if !current.isEmpty && !paragraph.isEmpty {
                    current += "\n"
                }
                current += paragraph
                if !isLastParagraph {
                    isParagraphBoundary = true
                    flush()
                }
            }
        }
        flush()
        return chunks
    }

    public static func splitSentences(_ paragraph: String) -> [String] {
        var result: [String] = []
        var buffer = ""
        let terminators: Set<Character> = [".", "!", "?", ";"]
        for ch in paragraph {
            buffer.append(ch)
            if terminators.contains(ch) {
                let nextCharIndex = paragraph.index(after: paragraph.startIndex)
                _ = nextCharIndex
                let trimmed = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    result.append(trimmed)
                }
                buffer = ""
            }
        }
        let tail = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
        if !tail.isEmpty {
            result.append(tail)
        }
        return result
    }
}

/// Translates a long document by splitting into chunks and stitching results with paragraph preservation.
public struct DocumentBatchTranslator: Sendable {
    public init() {}

    public func translateDocument(
        text: String,
        source: String?,
        target: String,
        using engine: TranslationEngine,
        maxChunkLength: Int = 450,
        onProgress: (@Sendable (Int, Int) -> Void)? = nil
    ) async throws -> String {
        let chunks = TextChunker.split(text, maxChunkLength: maxChunkLength)
        guard !chunks.isEmpty else { return "" }

        var outputParts: [String] = []
        let total = chunks.count
        for (idx, chunk) in chunks.enumerated() {
            let res = try await engine.translate(query: chunk.text, source: source, target: target)
            outputParts.append(res.translatedText)
            onProgress?(idx + 1, total)
        }

        var result = ""
        for (idx, part) in outputParts.enumerated() {
            let chunk = chunks[idx]
            if idx == 0 {
                result = part
            } else if chunk.isParagraphEnd {
                result += "\n" + part
            } else {
                result += " " + part
            }
        }
        return result
    }
}
