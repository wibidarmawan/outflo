//
//  Fakes.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation
@testable import Domain

/// In-memory transaction store.
actor FakeTransactionRepository: TransactionRepository {
    private var stored: [Transaction]
    /// How many times `save` ran, to check bulk changes use one write.
    private(set) var saveCount = 0
    /// How many times `saveAll` ran.
    private(set) var saveAllCount = 0
    /// How many times `deleteAll` ran.
    private(set) var deleteAllCount = 0

    init(_ transactions: [Transaction] = []) {
        stored = transactions
    }

    func all() -> [Transaction] { stored }

    func transactions(from: Date, to: Date) -> [Transaction] {
        stored.filter { $0.date >= from && $0.date < to }
    }

    func transaction(id: UUID) -> Transaction? {
        stored.first { $0.id == id }
    }

    func save(_ transaction: Transaction) {
        saveCount += 1
        if let index = stored.firstIndex(where: { $0.id == transaction.id }) {
            stored[index] = transaction
        } else {
            stored.append(transaction)
        }
    }

    func saveAll(_ transactions: [Transaction]) {
        saveAllCount += 1
        for transaction in transactions {
            if let index = stored.firstIndex(where: { $0.id == transaction.id }) {
                stored[index] = transaction
            } else {
                stored.append(transaction)
            }
        }
    }

    func delete(id: UUID) {
        stored.removeAll { $0.id == id }
    }

    func deleteAll(ids: [UUID]) {
        deleteAllCount += 1
        let idSet = Set(ids)
        stored.removeAll { idSet.contains($0.id) }
    }

    func replaceAll(with transactions: [Transaction]) {
        stored = transactions
    }

    func uncategorize(categoryID: UUID) {
        stored = stored.map { transaction in
            var updated = transaction
            if updated.categoryID == categoryID {
                updated.categoryID = nil
            }
            return updated
        }
    }
}

/// In-memory category store.
actor FakeCategoryRepository: CategoryRepository {
    private var stored: [Domain.Category]

    init(_ categories: [Domain.Category] = []) {
        stored = categories
    }

    func all() -> [Domain.Category] { stored }

    func save(_ category: Domain.Category) {
        if let index = stored.firstIndex(where: { $0.id == category.id }) {
            stored[index] = category
        } else {
            stored.append(category)
        }
    }

    func delete(id: UUID) {
        stored.removeAll { $0.id == id }
    }
}

/// In-memory category rule store.
actor FakeCategoryRuleRepository: CategoryRuleRepository {
    private var stored: [CategoryRule]

    init(_ rules: [CategoryRule] = []) {
        stored = rules
    }

    func all() -> [CategoryRule] { stored }

    func save(_ rule: CategoryRule) {
        if let index = stored.firstIndex(where: { $0.id == rule.id }) {
            stored[index] = rule
        } else {
            stored.append(rule)
        }
    }

    func delete(id: UUID) {
        stored.removeAll { $0.id == id }
    }

    func deleteAll(categoryID: UUID) {
        stored.removeAll { $0.categoryID == categoryID }
    }
}

/// A category rule store whose every call fails.
struct FailingCategoryRuleRepository: CategoryRuleRepository {
    struct Failure: Error {}

    func all() throws -> [CategoryRule] { throw Failure() }
    func save(_ rule: CategoryRule) throws { throw Failure() }
    func delete(id: UUID) throws { throw Failure() }
    func deleteAll(categoryID: UUID) throws { throw Failure() }
}

/// In-memory wallet store.
actor FakeWalletRepository: WalletRepository {
    private var stored: [Wallet]

    init(_ wallets: [Wallet] = []) {
        stored = wallets
    }

    func all() -> [Wallet] { stored }

    func wallet(id: UUID) -> Wallet? {
        stored.first { $0.id == id }
    }

    func save(_ wallet: Wallet) {
        if let index = stored.firstIndex(where: { $0.id == wallet.id }) {
            stored[index] = wallet
        } else {
            stored.append(wallet)
        }
    }

    func delete(id: UUID) {
        stored.removeAll { $0.id == id }
    }
}

/// In-memory debt store.
actor FakeDebtRepository: DebtRepository {
    private var stored: [Debt]
    private var storedPayments: [DebtPayment] = []

    init(_ debts: [Debt] = []) {
        stored = debts
    }

    func all() -> [Debt] { stored }

    func debt(id: UUID) -> Debt? {
        stored.first { $0.id == id }
    }

    func save(_ debt: Debt) {
        if let index = stored.firstIndex(where: { $0.id == debt.id }) {
            stored[index] = debt
        } else {
            stored.append(debt)
        }
    }

    func delete(id: UUID) {
        stored.removeAll { $0.id == id }
        storedPayments.removeAll { $0.debtID == id }
    }

    func payments(debtID: UUID) -> [DebtPayment] {
        storedPayments.filter { $0.debtID == debtID }
    }

    func save(_ debt: Debt, adding payment: DebtPayment) {
        save(debt)
        storedPayments.append(payment)
    }

    func save(_ debt: Debt, removingPayment id: UUID) {
        save(debt)
        storedPayments.removeAll { $0.id == id }
    }
}

/// In-memory store of money owed to the owner.
actor FakeMoneyOwedRepository: MoneyOwedRepository {
    private var stored: [MoneyOwed]
    /// Receives the rows saved together with an item.
    private let transactions: FakeTransactionRepository?

    init(_ moneyOwed: [MoneyOwed] = [], transactions: FakeTransactionRepository? = nil) {
        stored = moneyOwed
        self.transactions = transactions
    }

    func all() -> [MoneyOwed] { stored }

    func moneyOwed(id: UUID) -> MoneyOwed? {
        stored.first { $0.id == id }
    }

    func save(_ moneyOwed: MoneyOwed) {
        if let index = stored.firstIndex(where: { $0.id == moneyOwed.id }) {
            stored[index] = moneyOwed
        } else {
            stored.append(moneyOwed)
        }
    }

    func save(_ transaction: Domain.Transaction, with moneyOwed: MoneyOwed) async {
        await transactions?.save(transaction)
        save(moneyOwed)
    }

    func delete(id: UUID) {
        stored.removeAll { $0.id == id }
    }
}

/// In-memory store of fixed assets.
actor FakeFixedAssetRepository: FixedAssetRepository {
    private var stored: [FixedAsset]

    init(_ fixedAssets: [FixedAsset] = []) {
        stored = fixedAssets
    }

    func all() -> [FixedAsset] { stored }

    func fixedAsset(id: UUID) -> FixedAsset? {
        stored.first { $0.id == id }
    }

    func save(_ fixedAsset: FixedAsset) {
        if let index = stored.firstIndex(where: { $0.id == fixedAsset.id }) {
            stored[index] = fixedAsset
        } else {
            stored.append(fixedAsset)
        }
    }

    func delete(id: UUID) {
        stored.removeAll { $0.id == id }
    }
}

/// A wallet store whose every call fails, as when the store can't be read.
struct FailingWalletRepository: WalletRepository {
    struct ReadFailure: Error {}

    func all() throws -> [Wallet] { throw ReadFailure() }
    func wallet(id: UUID) throws -> Wallet? { throw ReadFailure() }
    func save(_ wallet: Wallet) throws { throw ReadFailure() }
    func delete(id: UUID) throws { throw ReadFailure() }
}

/// A category store that fails as when the store can't be read or written; reads can be left working.
struct FailingCategoryRepository: CategoryRepository {
    struct Failure: Error {}

    var failsReads = true

    func all() throws -> [Domain.Category] {
        guard !failsReads else { throw Failure() }
        return []
    }

    func save(_ category: Domain.Category) throws { throw Failure() }
    func delete(id: UUID) throws { throw Failure() }
}

/// A transaction store whose range query throws while every other call goes to `base`.
struct RangeFailingTransactionRepository: TransactionRepository {
    struct Failure: Error {}

    let base: FakeTransactionRepository

    func all() async -> [Transaction] { await base.all() }
    func transactions(from: Date, to: Date) throws -> [Transaction] { throw Failure() }
    func transaction(id: UUID) async -> Transaction? { await base.transaction(id: id) }
    func save(_ transaction: Transaction) async { await base.save(transaction) }
    func saveAll(_ transactions: [Transaction]) async { await base.saveAll(transactions) }
    func delete(id: UUID) async { await base.delete(id: id) }
    func deleteAll(ids: [UUID]) async { await base.deleteAll(ids: ids) }
    func uncategorize(categoryID: UUID) async { await base.uncategorize(categoryID: categoryID) }
}

/// In-memory intake status.
actor FakeIntakeStatusRepository: IntakeStatusRepository {
    private var current = IntakeStatus()

    func status() -> IntakeStatus { current }

    func recordReceived(at date: Date, ignored: Bool) {
        current.lastReceivedAt = date
        if ignored {
            current.ignoredCount += 1
        }
    }
}

/// In-memory settings; tests use it from one task at a time.
final class FakeSettingsRepository: SettingsRepository, @unchecked Sendable {
    private var stored: AppSettings

    init(_ settings: AppSettings = .defaults) {
        stored = settings
    }

    func load() -> AppSettings { stored }

    func save(_ settings: AppSettings) {
        stored = settings
    }
}

/// In-memory dismissed transfer pairs; tests use it from one task at a time.
final class FakeTransferDismissalRepository: TransferDismissalRepository, @unchecked Sendable {
    private var stored: Set<TransferPair>

    init(_ pairs: Set<TransferPair> = []) {
        stored = pairs
    }

    func dismissedPairs() -> Set<TransferPair> { stored }

    func dismiss(_ pair: TransferPair) {
        stored.insert(pair)
    }

    func replaceAll(with pairs: Set<TransferPair>) {
        stored = pairs
    }
}

/// Parser that returns scripted outcomes keyed by body.
struct FakeParser: BankNotificationParser {
    var appName = IntakeRules.bcaAppName
    var outcomes: [String: NotificationParseOutcome] = [:]

    func recognizes(title: String) -> Bool {
        title == IntakeRules.transactionTitle
    }

    func parse(body: String) -> NotificationParseOutcome {
        outcomes[body] ?? .unrecognized
    }
}

/// Generic reader that returns scripted suggestions and amount checks keyed by body.
struct FakeGenericReader: GenericNotificationReading {
    var suggestions: [String: NotificationSuggestion] = [:]
    var amountTexts: Set<String> = []

    func read(_ text: String) -> NotificationSuggestion {
        suggestions[text] ?? NotificationSuggestion()
    }

    func containsAmount(_ text: String) -> Bool {
        amountTexts.contains(text)
    }
}

/// Text recognizer that returns scripted rows by image, and throws for an image it doesn't know.
struct FakeReceiptTextRecognizer: ReceiptTextRecognizing {
    struct UnknownImage: Error {}

    var rowsByImage: [Data: [String]] = [:]

    func rows(in image: Data) throws -> [String] {
        guard let rows = rowsByImage[image] else { throw UnknownImage() }
        return rows
    }
}

/// In-memory records. Given a transaction store, its transactions live there, so other use cases can share them.
actor FakeRecordsRepository: RecordsRepository {
    private var stored: OutfloRecords
    private let transactions: FakeTransactionRepository

    init(_ records: OutfloRecords) {
        stored = records
        transactions = FakeTransactionRepository(records.transactions)
    }

    init(transactions: FakeTransactionRepository) {
        stored = OutfloRecords()
        self.transactions = transactions
    }

    func all() async -> OutfloRecords {
        OutfloRecords(
            transactions: await transactions.all(),
            categories: stored.categories,
            categoryRules: stored.categoryRules,
            wallets: stored.wallets,
            debts: stored.debts,
            debtPayments: stored.debtPayments,
            moneyOwed: stored.moneyOwed,
            fixedAssets: stored.fixedAssets
        )
    }

    func replaceAll(with records: OutfloRecords) async {
        stored = records
        await transactions.replaceAll(with: records.transactions)
    }
}

/// A records store that runs a step before each call to `base`; a step that throws makes the call fail.
struct InterceptedRecordsRepository: RecordsRepository {
    let base: FakeRecordsRepository
    var beforeReading: @Sendable () async throws -> Void = {}
    var beforeReplacing: @Sendable () async throws -> Void = {}

    func all() async throws -> OutfloRecords {
        try await beforeReading()
        return await base.all()
    }

    func replaceAll(with records: OutfloRecords) async throws {
        try await beforeReplacing()
        await base.replaceAll(with: records)
    }
}

/// Keeps encoded backups in memory; tests use it from one task at a time.
final class FakeBackupCoder: BackupCoding, @unchecked Sendable {
    private var encoded: [Data: Backup] = [:]
    private let readsBack: Backup?
    private let decodingError: BackupError?

    /// - Parameters:
    ///   - readsBack: what every file decodes to, instead of what was encoded into it.
    ///   - decodingError: what decoding any file throws.
    init(readsBack: Backup? = nil, decodingError: BackupError? = nil) {
        self.readsBack = readsBack
        self.decodingError = decodingError
    }

    func encode(_ backup: Backup) -> Data {
        let contents = Data(UUID().uuidString.utf8)
        encoded[contents] = backup
        return contents
    }

    func decode(_ contents: Data) throws -> Backup {
        if let decodingError { throw decodingError }
        guard let backup = readsBack ?? encoded[contents] else { throw BackupError.unreadable }
        return backup
    }
}

/// In-memory export history; tests use it from one task at a time.
final class FakeExportHistoryRepository: ExportHistoryRepository, @unchecked Sendable {
    private var exportedAt: Date?

    func lastExportedAt() -> Date? { exportedAt }

    func recordExport(at date: Date) {
        exportedAt = date
    }
}

/// In-memory safety copy; tests use it from one task at a time.
final class FakeSafetyCopyStore: SafetyCopyStore, @unchecked Sendable {
    struct Failure: Error {}

    /// A call that can be made to fail.
    enum Step {
        case stage, readStaged, promote, discard
    }

    /// The calls that throw for now.
    var failing: Set<Step> = []
    /// Runs just before the staged copy replaces the current one.
    var beforePromoting: () -> Void = {}
    private var currentContents: Data?
    private let currentSavedAt: Date?
    private var stagedContents: Data?

    init(current: Data? = nil, savedAt: Date? = nil, staged: Data? = nil) {
        currentContents = current
        currentSavedAt = savedAt
        stagedContents = staged
    }

    func current() -> Data? { currentContents }

    func savedAt() -> Date? { currentSavedAt }

    func stage(_ contents: Data) throws {
        guard !failing.contains(.stage) else {
            // The worst case: it fails after writing a part.
            stagedContents = Data()
            throw Failure()
        }
        stagedContents = contents
    }

    func staged() throws -> Data? {
        try check(.readStaged)
        return stagedContents
    }

    func promoteStaged() throws {
        try check(.promote)
        guard let stagedContents else { throw CocoaError(.fileNoSuchFile) }
        beforePromoting()
        currentContents = stagedContents
        self.stagedContents = nil
    }

    func discardStaged() throws {
        try check(.discard)
        stagedContents = nil
    }

    private func check(_ step: Step) throws {
        guard !failing.contains(step) else { throw Failure() }
    }
}

/// Holds whoever waits at it until the test opens it.
actor Gate {
    private var isOpen = false
    private var isReached = false
    private var held: [CheckedContinuation<Void, Never>] = []
    private var watchers: [CheckedContinuation<Void, Never>] = []

    /// Waits until the gate is open.
    func pass() async {
        isReached = true
        watchers.forEach { $0.resume() }
        watchers = []
        guard !isOpen else { return }
        await withCheckedContinuation { held.append($0) }
    }

    /// Waits until someone has arrived at the gate.
    func waitUntilReached() async {
        guard !isReached else { return }
        await withCheckedContinuation { watchers.append($0) }
    }

    func open() {
        isOpen = true
        held.forEach { $0.resume() }
        held = []
    }
}

/// A transaction store whose `save` waits at `gate` before storing; every other call goes to `base`.
struct GatedSaveTransactionRepository: TransactionRepository {
    let base: FakeTransactionRepository
    let gate: Gate

    func all() async -> [Transaction] { await base.all() }
    func transactions(from: Date, to: Date) async -> [Transaction] { await base.transactions(from: from, to: to) }
    func transaction(id: UUID) async -> Transaction? { await base.transaction(id: id) }
    func save(_ transaction: Transaction) async {
        await gate.pass()
        await base.save(transaction)
    }
    func saveAll(_ transactions: [Transaction]) async { await base.saveAll(transactions) }
    func delete(id: UUID) async { await base.delete(id: id) }
    func deleteAll(ids: [UUID]) async { await base.deleteAll(ids: ids) }
    func uncategorize(categoryID: UUID) async { await base.uncategorize(categoryID: categoryID) }
}

/// Set once a piece of work has finished.
actor CompletionFlag {
    private(set) var isSet = false

    func set() {
        isSet = true
    }
}
