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
    /// The notification described a payment that was already stored, so it was added to that transaction.
    case merged(Transaction)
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
    /// Shared with the other work that must not see a half-stored notification.
    private let queue: SerialQueue

    /// Creates the use case.
    public init(
        transactions: any TransactionRepository,
        categories: any CategoryRepository,
        categoryRules: any CategoryRuleRepository,
        wallets: any WalletRepository,
        intakeStatus: any IntakeStatusRepository,
        bankParsers: [any BankNotificationParser],
        genericReader: any GenericNotificationReading,
        now: @escaping @Sendable () -> Date,
        queue: SerialQueue = SerialQueue()
    ) {
        self.transactions = transactions
        self.categories = categories
        resolveCategory = ResolveCategory(categories: categories, rules: categoryRules)
        self.wallets = wallets
        self.intakeStatus = intakeStatus
        self.bankParsers = bankParsers
        self.genericReader = genericReader
        self.now = now
        self.queue = queue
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

        let nearby = await transactionsNearby(notification)
        let sameText = nearby?.filter { Self.hasSameText($0, as: notification) }
        if let sameText, sameText.contains(where: { Self.isExactCopy($0, of: notification) }) {
            return .ignoredDuplicate
        }

        let transaction = await makeTransaction(
            from: notification,
            bankParser: bankParser,
            possibleDuplicate: sameText?.isEmpty != true
        )
        // Read again: the owner may have confirmed, edited or deleted a row during the lookups above.
        let candidates = await transactionsNearby(notification) ?? []
        if let pair = Self.closestPair(for: transaction, in: candidates) {
            try await transactions.save(pair.merged)
            return .merged(pair.merged)
        }
        try await transactions.save(transaction)
        return .stored(transaction)
    }

    // MARK: - Payment pairs

    /// The stored transaction that `transaction` completes, preferring one not flagged as a duplicate, then the closest in time.
    private static func closestPair(for transaction: Transaction, in nearby: [Transaction]) -> PaymentPair? {
        nearby
            .sorted { lhs, rhs in
                if lhs.possibleDuplicate != rhs.possibleDuplicate {
                    return rhs.possibleDuplicate
                }
                return gap(lhs.date, transaction.date) < gap(rhs.date, transaction.date)
            }
            .lazy
            .compactMap { PaymentPair(first: $0, second: transaction) }
            .first
    }

    // MARK: - Duplicates

    /// Transactions dated close enough to matter to the duplicate check, both ends included.
    /// Nil when the lookup failed: a duplicate can't be ruled out, so the notification is stored flagged rather than lost.
    private func transactionsNearby(_ notification: IncomingNotification) async -> [Transaction]? {
        let start = notification.date.addingTimeInterval(-Self.counterpartWindow)
        let inclusiveEnd = Date(
            timeIntervalSinceReferenceDate: notification.date.addingTimeInterval(Self.counterpartWindow).timeIntervalSinceReferenceDate.nextUp
        )
        return try? await transactions.transactions(from: start, to: inclusiveEnd)
    }

    /// A merged transfer's `counterpartRawText` gets the duplicate window plus the match window, since the transfer keeps its outgoing date.
    private static let counterpartWindow = IntakeRules.duplicateWindow + TransferRules.matchWindow

    /// Whether `transaction` holds the notification's text within the duplicate window.
    /// Text is compared trimmed, as the parser reads it; the stored `rawText` stays verbatim.
    private static func hasSameText(_ transaction: Transaction, as notification: IncomingNotification) -> Bool {
        let text = comparableText(notification.body)
        let sameRawText = gap(transaction.date, notification.date) <= IntakeRules.duplicateWindow
            && transaction.rawText.map(comparableText) == text
        let sameCounterpartText = transaction.counterpartRawText.map(comparableText) == text
        return sameRawText || sameCounterpartText || hasSamePairedText(transaction, as: notification)
    }

    private static func hasSamePairedText(_ transaction: Transaction, as notification: IncomingNotification) -> Bool {
        guard let pairedRawText = transaction.pairedRawText, let pairedDate = transaction.pairedDate else {
            return false
        }
        return gap(pairedDate, notification.date) <= IntakeRules.duplicateWindow
            && comparableText(pairedRawText) == comparableText(notification.body)
    }

    /// Whether a transaction with the same text also has the notification's exact date.
    private static func isExactCopy(_ transaction: Transaction, of notification: IncomingNotification) -> Bool {
        if hasSamePairedText(transaction, as: notification) {
            return transaction.pairedDate == notification.date
        }
        return transaction.date == notification.date
    }

    private static func gap(_ lhs: Date, _ rhs: Date) -> TimeInterval {
        abs(lhs.timeIntervalSince(rhs))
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
