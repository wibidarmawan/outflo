//
//  LogTransactionFromNotification.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// What happened to an incoming notification.
public enum IntakeResult: Equatable, Sendable {
    case stored(Transaction)
    case ignoredDuplicate
    case ignoredNonTransaction
}

/// Sorts an incoming notification and stores it as a pending transaction (spec 7.1, 7.5).
public struct LogTransactionFromNotification: Sendable {
    private let transactions: any TransactionRepository
    private let categories: any CategoryRepository
    private let intakeStatus: any IntakeStatusRepository
    private let parser: any NotificationParsing
    private let now: @Sendable () -> Date
    /// One notification at a time, so the duplicate check and category lookup see every earlier save.
    private let queue = SerialQueue()

    /// Creates the use case.
    public init(
        transactions: any TransactionRepository,
        categories: any CategoryRepository,
        intakeStatus: any IntakeStatusRepository,
        parser: any NotificationParsing,
        now: @escaping @Sendable () -> Date
    ) {
        self.transactions = transactions
        self.categories = categories
        self.intakeStatus = intakeStatus
        self.parser = parser
        self.now = now
    }

    /// Stores, flags or ignores `notification`, and records that a notification arrived.
    public func callAsFunction(_ notification: IncomingNotification) async throws -> IntakeResult {
        try await queue.run {
            let result = try await intake(notification)
            try await intakeStatus.recordReceived(at: now(), ignored: result == .ignoredNonTransaction)
            return result
        }
    }

    // MARK: - Steps

    private func intake(_ notification: IncomingNotification) async throws -> IntakeResult {
        let hasTransactionTitle = notification.title == IntakeRules.transactionTitle
        guard hasTransactionTitle || parser.containsAmount(notification.body) else {
            return .ignoredNonTransaction
        }

        let sameText = try await transactionsWithSameText(near: notification)
        guard !sameText.contains(where: { $0.date == notification.date }) else {
            return .ignoredDuplicate
        }

        let outcome = hasTransactionTitle ? parser.parse(body: notification.body) : .unrecognized
        let transaction = try await makeTransaction(from: notification, outcome: outcome, possibleDuplicate: !sameText.isEmpty)
        try await transactions.save(transaction)
        return .stored(transaction)
    }

    /// Transactions with the same text dated within the duplicate window, both ends included.
    /// Text is compared trimmed, as the parser reads it; the stored `rawText` stays verbatim.
    private func transactionsWithSameText(near notification: IncomingNotification) async throws -> [Transaction] {
        let window = IntakeRules.duplicateWindow
        let start = notification.date.addingTimeInterval(-window)
        let inclusiveEnd = Date(
            timeIntervalSinceReferenceDate: notification.date.addingTimeInterval(window).timeIntervalSinceReferenceDate.nextUp
        )
        let text = Self.comparableText(notification.body)
        return try await transactions.transactions(from: start, to: inclusiveEnd)
            .filter { $0.rawText.map(Self.comparableText) == text }
    }

    private static func comparableText(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func makeTransaction(
        from notification: IncomingNotification,
        outcome: NotificationParseOutcome,
        possibleDuplicate: Bool
    ) async throws -> Transaction {
        var amount: Decimal?
        var categoryID: UUID?
        var parseResult = ParseResult.unrecognized
        if case .transaction(let parsedAmount, let categoryName) = outcome {
            amount = parsedAmount
            categoryID = try await findOrCreateCategoryID(named: categoryName)
            parseResult = .ok
        }
        return Transaction(
            amount: amount,
            date: notification.date,
            categoryID: categoryID,
            status: .pending,
            source: .notification,
            parseResult: parseResult,
            rawText: notification.body,
            possibleDuplicate: possibleDuplicate,
            createdAt: now()
        )
    }

    /// The id of the category named `name` (ignoring case), creating it as a myBCA category when it is new.
    private func findOrCreateCategoryID(named name: String) async throws -> UUID {
        let existing = try await categories.all()
        if let match = existing.first(where: { $0.isNamed(name) }) {
            return match.id
        }
        let style = CategoryCatalog.style(forName: name, existing: existing)
        let category = Category(name: name, origin: .bca, colorKey: style.colorKey, symbolName: style.symbolName)
        try await categories.save(category)
        return category.id
    }
}
