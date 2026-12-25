//
//  RestoreRecordKindTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import SwiftUI
import Testing
@testable import Outflo

@MainActor
@Suite struct RestoreRecordKindTests {
    /// Every kind has its own number, so a swapped one shows up.
    @Test func eachRowCountsItsOwnKind() {
        let counts = BackupCounts(transactions: 148, categories: 14, wallets: 4, debts: 3, moneyOwed: 1, fixedAssets: 2)

        #expect(RestoreRecordKind.allCases == [.transactions, .categories, .wallets, .debts, .moneyOwed, .fixedAssets])
        #expect(RestoreRecordKind.allCases.map { $0.count(in: counts) } == [148, 14, 4, 3, 1, 2])
    }

    @Test func eachRowNamesItsOwnKind() {
        let names: [LocalizedStringKey] = [
            "tab.transactions", "settings.categories", "tab.wallets", "debts.title", "owed.title", "fixedAssets.title",
        ]

        #expect(RestoreRecordKind.allCases.map(\.titleKey) == names)
    }
}
