// SPDX-License-Identifier: GPL-3.0-only

import Foundation
import AVFoundation

/// Native Text-to-Speech and remote TTS audio playback controller.
/// Uses `AVSpeechSynthesizer` for offline native pronunciation and `AVAudioPlayer`
/// with an LRU cache (max 10 entries, matching upstream `MAX_AUDIO_CACHE_SIZE`) for engine audio.
public final class SpeechService: @unchecked Sendable {
    public static let maxAudioCacheSize = 10

    private let synthesizer = AVSpeechSynthesizer()
    private var audioPlayer: AVAudioPlayer?
    private var temporaryAudioURL: URL?
    private let lock = NSLock()
    private var cacheOrder: [String] = []
    private var audioCache: [String: Data] = [:]

    public init() {}

    public var isNativeTTSAvailable: Bool {
        AVSpeechSynthesisVoice.speechVoices().count > 0
    }

    /// Speaks text using native AVSpeechSynthesizer in the requested language.
    /// Returns false if the language is unsupported by native TTS.
    @discardableResult
    public func speak(text: String, languageCode: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        stopPlayback()

        let normalized = LanguageCatalog.normalize(languageCode)
        let voice = AVSpeechSynthesisVoice(language: normalized.isEmpty ? "en-US" : normalized)
            ?? AVSpeechSynthesisVoice(language: mapIsoToBcp47(languageCode))

        let utterance = AVSpeechUtterance(string: trimmed)
        if let voice {
            utterance.voice = voice
        } else if !normalized.isEmpty {
            // Native TTS language is not supported on this device
            return false
        }
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        synthesizer.speak(utterance)
        return true
    }

    public func stopPlayback() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        lock.lock()
        audioPlayer?.stop()
        audioPlayer = nil
        if let temp = temporaryAudioURL {
            try? FileManager.default.removeItem(at: temp)
            temporaryAudioURL = nil
        }
        lock.unlock()
    }

    /// Caches raw audio bytes keyed by engine+language+text up to `maxAudioCacheSize`.
    public func cachedAudio(for key: String) -> Data? {
        lock.lock()
        defer { lock.unlock() }
        return audioCache[key]
    }

    public func storeAudio(_ data: Data, for key: String) {
        lock.lock()
        defer { lock.unlock() }
        if audioCache[key] == nil {
            cacheOrder.append(key)
            while cacheOrder.count > SpeechService.maxAudioCacheSize {
                let evicted = cacheOrder.removeFirst()
                audioCache.removeValue(forKey: evicted)
            }
        }
        audioCache[key] = data
    }

    public func cacheCount() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return audioCache.count
    }

    /// Plays raw audio bytes (MP3/WAV/OGG/etc.) using AVAudioPlayer.
    @discardableResult
    public func playRemoteAudio(data: Data, cacheKey: String) -> Bool {
        storeAudio(data, for: cacheKey)
        stopPlayback()

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("tts-voice-\(UUID().uuidString).mp3")
        do {
            try data.write(to: tempURL, options: .atomic)
            let player = try AVAudioPlayer(data: data)
            player.prepareToPlay()
            let started = player.play()
            lock.lock()
            self.audioPlayer = player
            self.temporaryAudioURL = tempURL
            lock.unlock()
            return started
        } catch {
            try? FileManager.default.removeItem(at: tempURL)
            return false
        }
    }

    private func mapIsoToBcp47(_ code: String) -> String {
        let norm = LanguageCatalog.normalize(code)
        switch norm {
        case "en": return "en-US"
        case "de": return "de-DE"
        case "fr": return "fr-FR"
        case "es": return "es-ES"
        case "it": return "it-IT"
        case "pt": return "pt-BR"
        case "ja": return "ja-JP"
        case "ko": return "ko-KR"
        case "zh": return "zh-CN"
        case "ar": return "ar-SA"
        default: return norm.isEmpty ? "en-US" : norm
        }
    }
}
