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
    private let resolveCategory: ResolveCategory
    private let wallets: any WalletRepository
    private let intakeStatus: any IntakeStatusRepository
    private let parser: any BankNotificationParser
    private let now: @Sendable () -> Date
    /// One notification at a time, so the duplicate check and category lookup see every earlier save.
    private let queue = SerialQueue()

    /// Creates the use case.
    public init(
        transactions: any TransactionRepository,
        categories: any CategoryRepository,
        categoryRules: any CategoryRuleRepository,
        wallets: any WalletRepository,
        intakeStatus: any IntakeStatusRepository,
        parser: any BankNotificationParser,
        now: @escaping @Sendable () -> Date
    ) {
        self.transactions = transactions
        self.categories = categories
        resolveCategory = ResolveCategory(categories: categories, rules: categoryRules)
        self.wallets = wallets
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
        guard hasTransactionTitle || Self.containsAmount(notification.body) else {
            return .ignoredNonTransaction
        }

        let sameText = await transactionsWithSameText(near: notification)
        if case .found(let matches) = sameText, matches.contains(where: { $0.date == notification.date }) {
            return .ignoredDuplicate
        }

        let outcome = hasTransactionTitle ? parser.parse(body: notification.body) : .unrecognized
        let transaction = await makeTransaction(from: notification, outcome: outcome, possibleDuplicate: sameText.mayBeDuplicate)
        try await transactions.save(transaction)
        return .stored(transaction)
    }

    /// What the duplicate check learned: the matches, or that the lookup failed and a duplicate can't be ruled out.
    private enum DuplicateLookup {
        case found([Transaction])
        case failed

        var mayBeDuplicate: Bool {
            switch self {
            case .found(let matches): !matches.isEmpty
            case .failed: true
            }
        }
    }

    /// Transactions with the same text dated within the duplicate window, both ends included.
    /// Text is compared trimmed, as the parser reads it; the stored `rawText` stays verbatim.
    /// A failed lookup yields `.failed`, so the notification is still stored (flagged) rather than lost.
    private func transactionsWithSameText(near notification: IncomingNotification) async -> DuplicateLookup {
        let window = IntakeRules.duplicateWindow
        let start = notification.date.addingTimeInterval(-window)
        let inclusiveEnd = Date(
            timeIntervalSinceReferenceDate: notification.date.addingTimeInterval(window).timeIntervalSinceReferenceDate.nextUp
        )
        let text = Self.comparableText(notification.body)
        guard let inWindow = try? await transactions.transactions(from: start, to: inclusiveEnd) else {
            return .failed
        }
        return .found(inWindow.filter { $0.rawText.map(Self.comparableText) == text })
    }

    private static func comparableText(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func makeTransaction(
        from notification: IncomingNotification,
        outcome: NotificationParseOutcome,
        possibleDuplicate: Bool
    ) async -> Transaction {
        var transaction = Transaction(
            amount: nil,
            date: notification.date,
            categoryID: nil,
            status: .pending,
            source: .notification,
            parseResult: .unrecognized,
            rawText: notification.body,
            possibleDuplicate: possibleDuplicate,
            createdAt: now(),
            kind: nil
        )
        if notification.title == IntakeRules.transactionTitle {
            transaction.walletID = await bcaWalletID()
        }
        guard case .transaction(let kind, let amount, let label, _) = outcome else {
            return transaction
        }
        transaction.amount = amount
        transaction.kind = kind == .expense ? .expense : .income
        transaction.label = label
        transaction.parseResult = .ok
        switch try? await resolveCategory(label: label, kind: kind) {
        case .category(let id, let guessed):
            transaction.categoryID = id
            transaction.categoryGuessed = guessed
        case .presetsNotApplied:
            if kind == .expense {
                transaction.categoryID = await findOrCreateExpenseCategoryID(named: label)
            }
        case nil:
            break
        }
        return transaction
    }

    /// The BCA wallet's id, or nil when there is none or the wallets can't be read, so a failed lookup never loses the notification.
    private func bcaWalletID() async -> UUID? {
        guard let stored = try? await wallets.all() else {
            return nil
        }
        return stored.first { $0.sourceAppNames.contains(IntakeRules.bcaAppName) }?.id
    }

    /// The id of the expense category named `name` (ignoring case), creating it as a myBCA category when it is new.
    /// Nil when the categories can't be read or saved, so the spending is stored uncategorized rather than lost.
    private func findOrCreateExpenseCategoryID(named name: String) async -> UUID? {
        guard let existing = try? await categories.all() else {
            return nil
        }
        if let match = existing.first(where: { $0.kind == .expense && $0.isNamed(name) }) {
            return match.id
        }
        let style = CategoryCatalog.style(forName: name, existing: existing)
        let category = Category(name: name, origin: .bca, colorKey: style.colorKey, symbolName: style.symbolName)
        guard (try? await categories.save(category)) != nil else {
            return nil
        }
        return category.id
    }

    /// Whether `text` holds "IDR" or "Rp" followed by a digit.
    /// If the marker pattern cannot be compiled, answers true so the notification is kept for review, not dropped.
    private static func containsAmount(_ text: String) -> Bool {
        guard let amountMarker = try? Regex(IntakeRules.amountMarkerPattern) else {
            return true
        }
        return text.contains(amountMarker)
    }
}
