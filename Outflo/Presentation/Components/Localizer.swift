//
//  Localizer.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation

/// Looks up String Catalog keys in the language chosen inside Outflo, for text built outside SwiftUI views.
enum Localizer {
    private static let bundleExtension = "lproj"

    /// Returns the translation of `key` in `language`, or the development-language text if that bundle is missing.
    static func string(_ key: String, language: AppLanguage) -> String {
        guard let path = Bundle.main.path(forResource: language.rawValue, ofType: bundleExtension),
              let bundle = Bundle(path: path) else {
            return Bundle.main.localizedString(forKey: key, value: nil, table: nil)
        }
        return bundle.localizedString(forKey: key, value: nil, table: nil)
    }
}
