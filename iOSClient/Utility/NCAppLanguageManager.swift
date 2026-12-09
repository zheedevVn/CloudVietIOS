// SPDX-FileCopyrightText: Nextcloud GmbH
// SPDX-FileCopyrightText: 2026 CloudViet contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import ObjectiveC.runtime
import Observation

enum NCAppLanguage: String, CaseIterable, Identifiable, Sendable {
    case vi = "vi"
    case en = "en"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .vi: return "Tiếng Việt"
        case .en: return "English"
        }
    }

    var shortCode: String {
        switch self {
        case .vi: return "VI"
        case .en: return "EN"
        }
    }
}

private final class NCLocalizedBundle: Bundle, @unchecked Sendable {
    nonisolated(unsafe) static var activeLanguageBundle: Bundle?
    nonisolated(unsafe) static var fallbackBundle: Bundle?

    override func localizedString(forKey key: String, value: String?, table tableName: String?) -> String {
        if let bundle = Self.activeLanguageBundle {
            let result = bundle.localizedString(forKey: key, value: value, table: tableName)
            if result != key {
                return result
            }
        }
        if let fallback = Self.fallbackBundle {
            let result = fallback.localizedString(forKey: key, value: value, table: tableName)
            if result != key {
                return result
            }
        }
        return super.localizedString(forKey: key, value: value, table: tableName)
    }
}

@MainActor
@Observable
final class NCAppLanguageManager {
    static let shared = NCAppLanguageManager()
    private static let defaultsKey = "CloudVietAppLanguage"

    private(set) var current: NCAppLanguage

    private init() {
        let saved = UserDefaults.standard.string(forKey: Self.defaultsKey)
        self.current = NCAppLanguage(rawValue: saved ?? "") ?? .vi
    }

    func applyInitialLanguage() {
        applyBundle(for: current)
    }

    func setLanguage(_ language: NCAppLanguage) {
        current = language
        UserDefaults.standard.set(language.rawValue, forKey: Self.defaultsKey)
        applyBundle(for: language)
    }

    func text(vi: String, en: String) -> String {
        current == .vi ? vi : en
    }

    private func applyBundle(for language: NCAppLanguage) {
        UserDefaults.standard.set([language.rawValue, language == .vi ? "en" : "vi"], forKey: "AppleLanguages")
        if let enPath = Bundle.main.path(forResource: "en", ofType: "lproj") {
            NCLocalizedBundle.fallbackBundle = Bundle(path: enPath)
        }
        if let path = Bundle.main.path(forResource: language.rawValue, ofType: "lproj"),
           let bundle = Bundle(path: path) {
            NCLocalizedBundle.activeLanguageBundle = bundle
        } else {
            NCLocalizedBundle.activeLanguageBundle = nil
        }
        if object_getClass(Bundle.main) != NCLocalizedBundle.self {
            object_setClass(Bundle.main, NCLocalizedBundle.self)
        }
    }
}
