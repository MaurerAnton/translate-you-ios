// SPDX-License-Identifier: GPL-3.0-only

import Foundation

/// Categorizes engines into Open Source / Self-hostable vs Proprietary.
public enum EngineCategory: String, CaseIterable, Sendable {
    case openSource = "Open Source / Self-hostable"
    case proprietary = "Proprietary"
}

/// Feature summary metadata for an engine used by engine selection UI and diagnostics.
public struct EngineCapabilitySummary: Identifiable, Hashable, Sendable {
    public var id: String { name }
    public let name: String
    public let category: EngineCategory
    public let defaultUrl: String
    public let urlModifiable: Bool
    public let apiKeyState: ApiKeyState
    public let supportsLanguageDetection: Bool
    public let supportsAudio: Bool
    public let supportedModels: [String]

    public var supportsCustomInstance: Bool { urlModifiable }
    public var requiresApiKey: Bool { apiKeyState == .required }
    public var supportsModels: Bool { !supportedModels.isEmpty }

    public var capabilityBadges: [String] {
        var badges: [String] = []
        if supportsLanguageDetection { badges.append("Auto-detect") }
        if supportsAudio { badges.append("TTS Audio") }
        if supportsCustomInstance { badges.append("Custom URL") }
        if supportsModels { badges.append("Models") }
        switch apiKeyState {
        case .required: badges.append("API Key Required")
        case .optional: badges.append("API Key Optional")
        case .disabled: break
        }
        return badges
    }

    public init(engine: TranslationEngine) {
        self.name = engine.name
        self.category = EngineCapabilitySummary.category(for: engine.name)
        self.defaultUrl = engine.defaultUrl
        self.urlModifiable = engine.urlModifiable
        self.apiKeyState = engine.apiKeyState
        self.supportsLanguageDetection = engine.supportsLanguageDetection
        self.supportsAudio = engine.supportsAudio
        self.supportedModels = engine.supportedModels
    }

    public static func category(for engineName: String) -> EngineCategory {
        switch engineName {
        case "Mozhi", "LibreTranslate", "Lingva", "SimplyTranslate", "MinT", "Apertium", "OneRing":
            return .openSource
        default:
            return .proprietary
        }
    }
}

/// Multi-select helper ported from upstream `MultiSelectList.kt` / `EngineSelectionDialog.kt`.
public struct MultiSelectEngineState: Equatable, Sendable {
    public var selectedNames: Set<String>
    public let availableEngines: [String]

    public init(selectedNames: Set<String>, availableEngines: [String]) {
        let allowed = Set(availableEngines)
        self.selectedNames = selectedNames.intersection(allowed)
        self.availableEngines = availableEngines
    }

    public mutating func toggle(_ name: String) {
        guard availableEngines.contains(name) else { return }
        if selectedNames.contains(name) {
            selectedNames.remove(name)
        } else {
            selectedNames.insert(name)
        }
    }

    public mutating func selectAll() {
        selectedNames = Set(availableEngines)
    }

    public mutating func clearAll() {
        selectedNames.removeAll()
    }
}
