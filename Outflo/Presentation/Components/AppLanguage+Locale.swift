//
//  AppLanguage+Locale.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation

extension AppLanguage {
    /// The locale SwiftUI uses to look up strings and format dates for this language.
    var locale: Locale {
        Locale(identifier: rawValue)
    }

    /// The locale used for numbers, with a region so grouping separators are right.
    var formattingLocale: Locale {
        switch self {
        case .english: Locale(identifier: "en_US")
        case .indonesian: Locale(identifier: "id_ID")
        }
    }

    /// The language matching `locale`, or English when it is neither.
    init(locale: Locale) {
        self = AppLanguage(rawValue: locale.language.languageCode?.identifier ?? "") ?? .english
    }
}
