import Foundation

nonisolated enum ColdBrewLocalization {
    static let englishLanguageCode = "en"
    static let portugueseBrazilLanguageCode = "pt-BR"

    @TaskLocal static var languageOverride: String?

    private final class Cache: @unchecked Sendable {
        private let lock = NSLock()
        private var bundles: [String: Bundle] = [:]
        private var locales: [String: Locale] = [:]
        let defaultSystemLanguage: String

        init() {
            self.defaultSystemLanguage = ColdBrewLocalization.resolvedLanguage(for: Locale.preferredLanguages)
        }

        func bundle(forLanguage language: String, in rootBundle: Bundle) -> Bundle {
            let cacheKey = "\(rootBundle.bundlePath)|\(language)"
            return lock.withLock {
                if let cached = bundles[cacheKey] {
                    return cached
                }
                let resolved: Bundle
                if let path = rootBundle.path(forResource: language, ofType: "lproj"),
                   let localizedBundle = Bundle(path: path) {
                    resolved = localizedBundle
                } else if let fallbackPath = rootBundle.path(forResource: englishLanguageCode, ofType: "lproj"),
                          let fallbackBundle = Bundle(path: fallbackPath) {
                    resolved = fallbackBundle
                } else {
                    resolved = rootBundle
                }
                bundles[cacheKey] = resolved
                return resolved
            }
        }

        func locale(forLanguage language: String) -> Locale {
            lock.withLock {
                if let cached = locales[language] {
                    return cached
                }
                let locale = Locale(identifier: language)
                locales[language] = locale
                return locale
            }
        }
    }

    private static let cache = Cache()

    static func resolvedLanguage(for preferredLanguages: [String] = Locale.preferredLanguages) -> String {
        guard let primary = preferredLanguages.first?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(),
            !primary.isEmpty else {
            return englishLanguageCode
        }

        let normalized = primary.replacingOccurrences(of: "_", with: "-")
        if normalized == "pt" || normalized.hasPrefix("pt-") {
            return portugueseBrazilLanguageCode
        }

        return englishLanguageCode
    }

    static func activeLanguage() -> String {
        if let override = languageOverride {
            return resolvedLanguage(for: [override])
        }
        return cache.defaultSystemLanguage
    }

    static func activeLanguage(preferredLanguages: [String]) -> String {
        if let override = languageOverride {
            return resolvedLanguage(for: [override])
        }
        return resolvedLanguage(for: preferredLanguages)
    }

    static func bundle(in rootBundle: Bundle = .main) -> Bundle {
        let language = activeLanguage()
        return cache.bundle(forLanguage: language, in: rootBundle)
    }

    static func bundle(
        preferredLanguages: [String],
        in rootBundle: Bundle = .main
    ) -> Bundle {
        let language = activeLanguage(preferredLanguages: preferredLanguages)
        return cache.bundle(forLanguage: language, in: rootBundle)
    }

    static func locale(forLanguage language: String) -> Locale {
        cache.locale(forLanguage: language)
    }

    static func string(_ key: String) -> String {
        let targetBundle = bundle(in: .main)
        return targetBundle.localizedString(forKey: key, value: nil, table: "Localizable")
    }

    static func string(_ key: String, preferredLanguages: [String]) -> String {
        let targetBundle = bundle(preferredLanguages: preferredLanguages)
        return targetBundle.localizedString(forKey: key, value: nil, table: "Localizable")
    }
}

nonisolated enum L10n {
    static func tr(_ key: String) -> String {
        ColdBrewLocalization.string(key)
    }

    static func fmt(_ key: String, _ arguments: CVarArg...) -> String {
        let format = tr(key)
        let locale = ColdBrewLocalization.locale(forLanguage: ColdBrewLocalization.activeLanguage())
        return String(format: format, locale: locale, arguments: arguments)
    }
}
