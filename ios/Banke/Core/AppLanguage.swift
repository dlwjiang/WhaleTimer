import Foundation

enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case en, ja, ko
    case simplifiedChinese = "zh-Hans", traditionalChinese = "zh-Hant"
    case es, brazilianPortuguese = "pt-BR", fr, de
    var id: String { rawValue }
    var nativeName: String {
        switch self {
        case .en: "English"
        case .ja: "日本語"
        case .ko: "한국어"
        case .simplifiedChinese: "简体中文"
        case .traditionalChinese: "繁體中文"
        case .es: "Español"
        case .brazilianPortuguese: "Português (Brasil)"
        case .fr: "Français"
        case .de: "Deutsch"
        }
    }
    var voiceDirectory: String { self == .traditionalChinese ? "zh-Hans" : rawValue }
    var speechLocale: String {
        switch self {
        case .en: "en-US"
        case .ja: "ja-JP"
        case .ko: "ko-KR"
        case .simplifiedChinese: "zh-CN"
        case .traditionalChinese: "zh-TW"
        case .es: "es-MX"
        case .brazilianPortuguese: "pt-BR"
        case .fr: "fr-FR"
        case .de: "de-DE"
        }
    }
    static func resolve(preference: String, preferredLanguages: [String] = Locale.preferredLanguages) -> AppLanguage {
        if let explicit = AppLanguage(rawValue: preference) { return explicit }
        let match = Bundle.preferredLocalizations(from: allCases.map(\.rawValue), forPreferences: preferredLanguages).first ?? "en"
        return AppLanguage(rawValue: match) ?? .en
    }
}

private final class LocalizedBundleCache: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [String: Bundle] = [:]

    func bundle(for language: AppLanguage, in bundle: Bundle) -> Bundle {
        let key = "\(bundle.bundlePath)|\(language.rawValue)"
        lock.lock()
        if let cached = storage[key] {
            lock.unlock()
            return cached
        }
        lock.unlock()
        let resolved = bundle.path(forResource: language.rawValue, ofType: "lproj").flatMap(Bundle.init(path:)) ?? bundle
        lock.lock()
        storage[key] = resolved
        lock.unlock()
        return resolved
    }
}

private final class AppLanguageCache: @unchecked Sendable {
    private let lock = NSLock()
    private var cached: AppLanguage?
    private var observersRegistered = false

    func resolve(using loader: () -> AppLanguage) -> AppLanguage {
        lock.lock()
        if !observersRegistered {
            observersRegistered = true
            NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: nil) { [weak self] _ in
                self?.invalidate()
            }
            NotificationCenter.default.addObserver(forName: NSLocale.currentLocaleDidChangeNotification, object: nil, queue: nil) { [weak self] _ in
                self?.invalidate()
            }
        }
        if let cached {
            lock.unlock()
            return cached
        }
        lock.unlock()

        let resolved = loader()
        lock.lock()
        cached = resolved
        lock.unlock()
        return resolved
    }

    func invalidate() {
        lock.lock()
        cached = nil
        lock.unlock()
    }
}

/// Dynamic strings and notifications use the same selected locale as SwiftUI.
/// App Store prices remain in the Apple Account's storefront currency.
enum L10n {
    static let preferenceKey = "banke.language"
    private static let bundleCache = LocalizedBundleCache()
    private static let languageCache = AppLanguageCache()

    static var language: AppLanguage {
        if SharedStorage.isExtensionProcess {
            let preference = SharedStorage.defaults.string(forKey: preferenceKey) ?? "system"
            return AppLanguage.resolve(preference: preference)
        }
        return languageCache.resolve {
            let preference = UserDefaults.standard.string(forKey: preferenceKey)
                ?? SharedStorage.defaults.string(forKey: preferenceKey)
                ?? "system"
            return AppLanguage.resolve(preference: preference)
        }
    }

    static func invalidateLanguageCache() {
        languageCache.invalidate()
    }

    static func syncPreferenceToSharedGroup(_ preference: String) {
        if SharedStorage.defaults.string(forKey: preferenceKey) != preference {
            SharedStorage.defaults.set(preference, forKey: preferenceKey)
        }
        languageCache.invalidate()
    }
    static var locale: Locale { Locale(identifier: language.rawValue) }
    static func text(_ key: String, _ args: CVarArg...) -> String {
        translate(key, language: language, args: args)
    }
    static func translate(_ key: String, language: AppLanguage, _ firstArg: CVarArg, _ rest: CVarArg...) -> String {
        translate(key, language: language, bundle: .main, args: [firstArg] + rest)
    }
    static func translate(_ key: String, language: AppLanguage, bundle: Bundle = .main, args: [CVarArg] = []) -> String {
        let localized = bundleCache.bundle(for: language, in: bundle)
        let format = localized.localizedString(forKey: key, value: key, table: "Localizable")
        return args.isEmpty ? format : String(format: format, locale: Locale(identifier: language.rawValue), arguments: args)
    }
    static func voice(_ cue: String, companion: Companion) -> String {
        voice(cue, companion: companion, language: language)
    }
    static func voice(_ cue: String, companion: Companion, language: AppLanguage) -> String {
        translate(cue == "greeting" ? "voice.greeting.\(companion.voiceProfile.rawValue)" : "voice.\(cue)", language: language)
    }
}
