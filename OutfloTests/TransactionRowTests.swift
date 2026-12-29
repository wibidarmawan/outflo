//
//  TransactionRowTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 29/12/26.
//

import Domain
import Foundation
import Testing
@testable import Outflo

@MainActor
@Suite struct TransactionRowTests {
    private let wallet = Wallet(
        name: "BCA",
        type: .bank,
        colorKey: .blue,
        symbolName: "building.columns.fill",
        openingBalance: 0,
        balanceStartDate: Date(timeIntervalSince1970: 1_797_000_000)
    )
    private let personID = UUID()

    private func transfer(from source: UUID?, to destination: UUID?) -> Domain.Transaction {
        let date = Date(timeIntervalSince1970: 1_797_000_000)
        return Domain.Transaction(
            amount: 500_000, date: date, status: .confirmed, source: .manual, parseResult: .ok, createdAt: date,
            kind: .transfer, walletID: source, destinationWalletID: destination, moneyOwedID: personID
        )
    }

    private func title(_ transaction: Domain.Transaction, names: [UUID: String], language: AppLanguage = .english) -> String {
        TransactionRow.transferTitle(
            for: transaction, wallets: [wallet.id: wallet], moneyOwedNames: names, language: language
        )
    }

    @Test func linkedRowTitleNamesThePerson() {
        let names = [personID: "Budi"]

        #expect(title(transfer(from: wallet.id, to: nil), names: names) == "BCA → Budi")
        #expect(title(transfer(from: nil, to: wallet.id), names: names) == "Budi → BCA")
    }

    @Test func deletedPersonShowsAsDeleted() {
        let loan = transfer(from: wallet.id, to: nil)

        #expect(title(loan, names: [:]) == "BCA → Deleted money owed")
        #expect(title(loan, names: [:], language: .indonesian) == "BCA → Piutang terhapus")
    }
}
