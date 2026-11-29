import Foundation

nonisolated enum ColdBrewLocalization {
    static let englishLanguageCode = "en"
    static let portugueseBrazilLanguageCode = "pt-BR"

    @TaskLocal static var languageOverride: String?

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

    static func activeLanguage(preferredLanguages: [String] = Locale.preferredLanguages) -> String {
        if let override = languageOverride {
            return resolvedLanguage(for: [override])
        }
        return resolvedLanguage(for: preferredLanguages)
    }

    static func bundle(
        preferredLanguages: [String] = Locale.preferredLanguages,
        in rootBundle: Bundle = .main
    ) -> Bundle {
        let language = activeLanguage(preferredLanguages: preferredLanguages)
        if let path = rootBundle.path(forResource: language, ofType: "lproj"),
           let localizedBundle = Bundle(path: path) {
            return localizedBundle
        }
        if let fallbackPath = rootBundle.path(forResource: englishLanguageCode, ofType: "lproj"),
           let fallbackBundle = Bundle(path: fallbackPath) {
            return fallbackBundle
        }
        return rootBundle
    }

    static func string(_ key: String, preferredLanguages: [String] = Locale.preferredLanguages) -> String {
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
        let locale = Locale(identifier: ColdBrewLocalization.activeLanguage())
        return String(format: format, locale: locale, arguments: arguments)
    }
}
