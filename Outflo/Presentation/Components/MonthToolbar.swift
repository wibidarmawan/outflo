//
//  MonthToolbar.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import SwiftUI

/// The ‹ › buttons that step between months, as one trailing group; › is disabled on the current month.
struct MonthToolbar: ToolbarContent {
    // MARK: - Properties

    let canGoToNextMonth: Bool
    let previousMonth: @MainActor () async -> Void
    let nextMonth: @MainActor () async -> Void

    // MARK: - Body

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button("summary.previousMonth", systemImage: "chevron.left") {
                Task { await previousMonth() }
            }
            .tint(Color(.ink))
            Button("summary.nextMonth", systemImage: "chevron.right") {
                Task { await nextMonth() }
            }
            .tint(Color(.ink))
            .disabled(!canGoToNextMonth)
        }
    }
}

/// The month as a screen title.
enum MonthTitle {
    /// Returns "December 2026" in `language`; a resolved string, because the navigation bar keeps a key's old translation.
    static func string(_ month: Date, language: AppLanguage) -> String {
        month.formatted(.dateTime.month(.wide).year().locale(language.locale))
    }
}
