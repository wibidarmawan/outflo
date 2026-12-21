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
    private let bankParsers: [any BankNotificationParser]
    private let genericReader: any GenericNotificationReading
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
        bankParsers: [any BankNotificationParser],
        genericReader: any GenericNotificationReading,
        now: @escaping @Sendable () -> Date
    ) {
        self.transactions = transactions
        self.categories = categories
        resolveCategory = ResolveCategory(categories: categories, rules: categoryRules)
        self.wallets = wallets
        self.intakeStatus = intakeStatus
        self.bankParsers = bankParsers
        self.genericReader = genericReader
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
        let bankParser = bankParsers.first { $0.recognizes(title: notification.title) }
        guard bankParser != nil || genericReader.containsAmount(notification.body) else {
            return .ignoredNonTransaction
        }

        let sameText = await transactionsWithSameText(near: notification)
        if case .found(let matches) = sameText, matches.contains(where: { $0.date == notification.date }) {
            return .ignoredDuplicate
        }

        let transaction = await makeTransaction(
            from: notification,
            bankParser: bankParser,
            possibleDuplicate: sameText.mayBeDuplicate
        )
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
    /// A merged transfer's `counterpartRawText` gets the duplicate window plus the match window, since the transfer keeps its outgoing date.
    /// Text is compared trimmed, as the parser reads it; the stored `rawText` stays verbatim.
    /// A failed lookup yields `.failed`, so the notification is still stored (flagged) rather than lost.
    private func transactionsWithSameText(near notification: IncomingNotification) async -> DuplicateLookup {
        let rawTextWindow = IntakeRules.duplicateWindow
        let counterpartWindow = IntakeRules.duplicateWindow + TransferRules.matchWindow
        let start = notification.date.addingTimeInterval(-counterpartWindow)
        let inclusiveEnd = Date(
            timeIntervalSinceReferenceDate: notification.date.addingTimeInterval(counterpartWindow).timeIntervalSinceReferenceDate.nextUp
        )
        let text = Self.comparableText(notification.body)
        guard let inWindow = try? await transactions.transactions(from: start, to: inclusiveEnd) else {
            return .failed
        }
        return .found(inWindow.filter { transaction in
            let gap = abs(transaction.date.timeIntervalSince(notification.date))
            let sameRawText = gap <= rawTextWindow && transaction.rawText.map(Self.comparableText) == text
            let sameCounterpartText = transaction.counterpartRawText.map(Self.comparableText) == text
            return sameRawText || sameCounterpartText
        })
    }

    private static func comparableText(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func makeTransaction(
        from notification: IncomingNotification,
        bankParser: (any BankNotificationParser)?,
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
        transaction.walletID = await walletID(for: notification, bankParser: bankParser)

        if let bankParser,
           case .transaction(let kind, let amount, let label, let sourceCategory) = bankParser.parse(body: notification.body)
        {
            transaction.amount = amount
            transaction.kind = kind == .expense ? .expense : .income
            transaction.label = label
            transaction.parseResult = .ok
            switch try? await resolveCategory(label: label, kind: kind, sourceCategory: sourceCategory) {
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

        let suggestion = genericReader.read(notification.body)
        transaction.amount = suggestion.amount
        transaction.kind = suggestion.kind.map { $0 == .expense ? .expense : .income }
        transaction.label = suggestion.label
        transaction.possiblePromo = suggestion.possiblePromo
        if let kind = suggestion.kind,
           let label = suggestion.label,
           !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           case .category(let id, let guessed) = try? await resolveCategory(label: label, kind: kind)
        {
            transaction.categoryID = id
            transaction.categoryGuessed = guessed
        }
        return transaction
    }

    /// The matching wallet's id, or nil when none matches or the wallets can't be read, so a failed lookup never loses the notification.
    private func walletID(
        for notification: IncomingNotification,
        bankParser: (any BankNotificationParser)?
    ) async -> UUID? {
        let trimmedApp = notification.appName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let appNameToMatch: String?
        if let trimmedApp, !trimmedApp.isEmpty {
            appNameToMatch = trimmedApp
        } else {
            appNameToMatch = bankParser?.appName
        }
        guard let appNameToMatch, let stored = try? await wallets.all() else {
            return nil
        }
        return stored.first { $0.ownsSourceApp(named: appNameToMatch) }?.id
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
}
