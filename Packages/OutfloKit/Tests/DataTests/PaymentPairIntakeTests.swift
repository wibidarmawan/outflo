//
//  PaymentPairIntakeTests.swift
//  DataTests
//
//  Created by Wibi Darmawan on 24/12/26.
//

@testable import Data
import Domain
import Foundation
import Testing

/// myBCA can send two texts about one QRIS payment; intake must keep one transaction holding both.
/// Runs the real parsers against an in-memory store.
@Suite struct PaymentPairIntakeTests {
    private static let paymentDate = Date(timeIntervalSince1970: 1_800_000_000)
    private static let diaryBody = "You spent IDR 12,600.00 at Groceries."
    private static let detailBody = "QRIS payment of IDR 12,600.00 at IDM INDOMARET D."
    private static let merchant = "IDM INDOMARET D"

    private let transactions: SwiftDataTransactionRepository
    private let categories: SwiftDataCategoryRepository
    private let wallets: SwiftDataWalletRepository
    private let intake: LogTransactionFromNotification

    init() async throws {
        let container = try OutfloStore.makeContainer(inMemory: true)
        transactions = SwiftDataTransactionRepository(modelContainer: container)
        categories = SwiftDataCategoryRepository(modelContainer: container)
        wallets = SwiftDataWalletRepository(modelContainer: container)
        intake = LogTransactionFromNotification(
            transactions: transactions,
            categories: categories,
            categoryRules: SwiftDataCategoryRuleRepository(modelContainer: container),
            wallets: wallets,
            intakeStatus: InMemoryIntakeStatusRepository(),
            bankParsers: [BCANotificationParser()],
            genericReader: GenericNotificationReader(),
            now: { Self.paymentDate }
        )
        for (name, app) in [("BCA", IntakeRules.bcaAppName), ("GoPay", "GoPay")] {
            try await wallets.save(Wallet(
                name: name, type: .bank, colorKey: .blue, symbolName: "building.columns", openingBalance: 0,
                balanceStartDate: Self.paymentDate, sourceAppNames: [app]
            ))
        }
    }

    private func diary(_ body: String = diaryBody, after seconds: TimeInterval = 0) -> IncomingNotification {
        IncomingNotification(
            title: IntakeRules.transactionTitle,
            body: body,
            date: Self.paymentDate.addingTimeInterval(seconds),
            appName: IntakeRules.bcaAppName
        )
    }

    private func detail(
        _ body: String = detailBody,
        after seconds: TimeInterval = 0,
        appName: String = IntakeRules.bcaAppName
    ) -> IncomingNotification {
        IncomingNotification(
            title: "QRIS",
            body: body,
            date: Self.paymentDate.addingTimeInterval(seconds),
            appName: appName
        )
    }

    // MARK: - Merging

    @Test(arguments: [true, false])
    func bothTextsBecomeOneTransaction(detailFirst: Bool) async throws {
        let first = detailFirst ? detail() : diary()
        let second = detailFirst ? diary(after: 2) : detail(after: 2)
        _ = try await intake(first)

        let result = try await intake(second)

        let stored = try await transactions.all()
        let merged = try #require(stored.first)
        #expect(stored.count == 1)
        #expect(result == .merged(merged))
        #expect(merged.amount == 12_600)
        #expect(merged.kind == .expense)
        #expect(merged.status == .pending)
        #expect(merged.parseResult == .ok)
        #expect(merged.label == "Groceries")
        #expect(merged.note == Self.merchant)
        #expect(merged.date == first.date)
        #expect(merged.rawText == first.body)
        #expect(merged.pairedRawText == second.body)
        #expect(merged.pairedDate == second.date)
        #expect(merged.possibleDuplicate == false)
        let groceries = try #require(try await categories.all().first { $0.name == "Groceries" })
        #expect(merged.categoryID == groceries.id)
    }

    @Test func pairsAtTheWindowEdge() async throws {
        _ = try await intake(detail())
        _ = try await intake(diary(after: IntakeRules.paymentPairWindow))

        #expect(try await transactions.all().count == 1)
    }

    @Test func mergeKeepsTheOwnersNote() async throws {
        _ = try await intake(diary())
        var noted = try #require(try await transactions.all().first)
        noted.note = "Air minum"
        try await transactions.save(noted)

        _ = try await intake(detail(after: 2))

        #expect(try await transactions.all().map(\.note) == ["Air minum · \(Self.merchant)"])
    }

    @Test func twoPaymentsOfTheSameAmountStayTwo() async throws {
        for notification in [detail(), diary(after: 1), detail(after: 20), diary(after: 21)] {
            _ = try await intake(notification)
        }

        let stored = try await transactions.all()
        #expect(stored.count == 2)
        #expect(stored.allSatisfy { $0.pairedRawText != nil })
    }

    // MARK: - Not merging

    @Test func differentPaymentsAreNotMerged() async throws {
        let others = [
            diary("You spent IDR 12,700.00 at Groceries.", after: 1),
            diary("You received IDR 12,600.00 from BUDI.", after: 1),
            diary(after: IntakeRules.paymentPairWindow + 1),
        ]
        for other in others {
            for old in try await transactions.all() {
                try await transactions.delete(id: old.id)
            }
            _ = try await intake(detail())
            _ = try await intake(other)

            #expect(try await transactions.all().count == 2, "\(other.body)")
        }
    }

    @Test(arguments: ["GoPay", "Unknown App"])
    func otherWalletsAreNotMerged(appName: String) async throws {
        _ = try await intake(detail(appName: appName))
        _ = try await intake(diary(after: 1))

        #expect(try await transactions.all().count == 2)
    }

    @Test func paymentsWithoutAWalletAreNotMerged() async throws {
        for wallet in try await wallets.all() {
            try await wallets.delete(id: wallet.id)
        }
        _ = try await intake(detail())
        _ = try await intake(diary(after: 1))

        #expect(try await transactions.all().count == 2)
    }

    @Test func promoIsNotMerged() async throws {
        _ = try await intake(diary())
        _ = try await intake(detail("Promo: payment of IDR 12,600.00 at Toko A", after: 1))

        #expect(try await transactions.all().count == 2)
    }

    @Test func confirmedTransactionIsLeftAlone() async throws {
        _ = try await intake(diary())
        var confirmed = try #require(try await transactions.all().first)
        confirmed.status = .confirmed
        try await transactions.save(confirmed)

        _ = try await intake(detail(after: 1))

        let stored = try await transactions.all()
        #expect(stored.count == 2)
        #expect(stored.contains(confirmed))
    }

    // MARK: - Copies of a merged payment

    /// Two installed automations deliver every notification twice, with the same date.
    @Test func exactCopiesOfBothTextsAreIgnored() async throws {
        _ = try await intake(detail())
        _ = try await intake(diary(after: 2))

        #expect(try await intake(detail()) == .ignoredDuplicate)
        #expect(try await intake(diary(after: 2)) == .ignoredDuplicate)
        #expect(try await transactions.all().count == 1)
    }

    @Test func laterCopyOfThePairedTextIsFlagged() async throws {
        _ = try await intake(detail())
        _ = try await intake(diary(after: 2))

        let result = try await intake(diary(after: 2 + IntakeRules.duplicateWindow))

        guard case .stored(let copy) = result else {
            Issue.record("Expected .stored, got \(result)")
            return
        }
        #expect(copy.possibleDuplicate)
    }
}
