import Foundation

/// User-selectable interface language for AuraNotch.
/// Defaults to `.system`, which automatically follows macOS preferred languages (Simplified Chinese vs. English).
public enum AppLanguage: String, CaseIterable, Codable, Identifiable, Sendable {
    case system = "system"
    case english = "en"
    case simplifiedChinese = "zh-Hans"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .system: return AuraL10n.t("跟随系统", en: "Follow System")
        case .english: return "English"
        case .simplifiedChinese: return "简体中文"
        }
    }
}

/// Zero-dependency, Swift 6 concurrency-safe runtime localization helper for SwiftPM `.app` bundles.
public enum AuraL10n {
    private final class State: @unchecked Sendable {
        let lock = NSLock()
        var current: AppLanguage = .system
    }

    private static let state = State()

    public static var currentLanguage: AppLanguage {
        state.lock.lock()
        defer { state.lock.unlock() }
        return state.current
    }

    public static func setLanguage(_ language: AppLanguage) {
        state.lock.lock()
        state.current = language
        state.lock.unlock()
    }

    /// Resolves whether English copy should be displayed for the given language setting and OS preferred languages.
    public static func resolvedIsEnglish(
        for language: AppLanguage? = nil,
        preferredLanguages: [String] = Locale.preferredLanguages
    ) -> Bool {
        let active = language ?? currentLanguage
        switch active {
        case .english:
            return true
        case .simplifiedChinese:
            return false
        case .system:
            guard let primary = preferredLanguages.first?.lowercased() else {
                return true
            }
            return !primary.hasPrefix("zh")
        }
    }

    /// Returns localized string (`zh` for Simplified Chinese, `en` for English) based on active `AppLanguage`.
    @inline(__always)
    public static func t(_ zh: String, en: String) -> String {
        resolvedIsEnglish() ? en : zh
    }
}
