//
//  BackupUseCaseTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct BackupUseCaseTests {
    private static let fixedNow = Date(timeIntervalSince1970: 1_800_000_000)
    private static let appVersion = "1.2"

    private let records = OutfloRecords(
        transactions: [TransactionFixtures.make(), TransactionFixtures.make(amount: 25_000)],
        categories: [Category(name: "Food", origin: .user, colorKey: .orange, symbolName: "fork.knife")]
    )
    private let pair = TransferPair(outgoingID: UUID(), incomingID: UUID())

    private func makeExport(
        records: any RecordsRepository,
        coder: any BackupCoding,
        queue: SerialQueue = SerialQueue()
    ) -> ExportBackup {
        ExportBackup(
            records: records,
            dismissals: FakeTransferDismissalRepository([pair]),
            coder: coder,
            queue: queue,
            appVersion: Self.appVersion,
            now: { Self.fixedNow }
        )
    }

    private func makeIntake(
        transactions: any TransactionRepository,
        queue: SerialQueue
    ) -> LogTransactionFromNotification {
        LogTransactionFromNotification(
            transactions: transactions,
            categories: FakeCategoryRepository(),
            categoryRules: FakeCategoryRuleRepository(),
            wallets: FakeWalletRepository(),
            intakeStatus: FakeIntakeStatusRepository(),
            bankParsers: [FakeParser()],
            genericReader: FakeGenericReader(),
            now: { Self.fixedNow },
            queue: queue
        )
    }

    private func makeNotification() -> IncomingNotification {
        IncomingNotification(title: IntakeRules.transactionTitle, body: "Kamu belanja", date: Self.fixedNow)
    }

    private func makePreview(
        records: any RecordsRepository,
        coder: any BackupCoding,
        safetyCopies: any SafetyCopyStore = FakeSafetyCopyStore(),
        queue: SerialQueue = SerialQueue()
    ) -> PreviewRestore {
        PreviewRestore(
            records: records,
            dismissals: FakeTransferDismissalRepository([pair]),
            coder: coder,
            safetyCopies: safetyCopies,
            settings: FakeSettingsRepository(),
            queue: queue,
            appVersion: Self.appVersion,
            now: { Self.fixedNow }
        )
    }

    private func makeBackup(_ records: OutfloRecords) -> Backup {
        Backup(
            records: records,
            dismissedTransferPairs: [pair],
            exportedAt: Self.fixedNow.addingTimeInterval(-86_400),
            appVersion: "1.1"
        )
    }

    /// Records with a different number of each kind, so swapped counts show up.
    private func makeRecordsOfEveryKind() -> OutfloRecords {
        let day = Self.fixedNow
        return OutfloRecords(
            transactions: (1...2).map { TransactionFixtures.make(amount: Decimal($0 * 1_000)) },
            categories: [Category(name: "Food", origin: .user, colorKey: .orange, symbolName: "fork.knife")],
            categoryRules: (1...7).map { CategoryRule(label: "Shop \($0)", kind: .expense, categoryID: UUID()) },
            wallets: (1...3).map { makeWallet(name: "Wallet \($0)") },
            debts: (1...4).map {
                Debt(name: "Debt \($0)", remainingAmount: 2_000, dueDate: day, dueDay: 5, repeatsMonthly: true, createdAt: day)
            },
            debtPayments: (1...8).map { _ in makeDebtPayment() },
            moneyOwed: (1...5).map { MoneyOwed(name: "Friend \($0)", remainingAmount: 3_000, createdAt: day) },
            fixedAssets: (1...6).map { FixedAsset(name: "Asset \($0)", value: 4_000, valueDate: day, createdAt: day) }
        )
    }

    private func makeWallet(name: String) -> Wallet {
        Wallet(
            name: name,
            type: .bank,
            colorKey: .blue,
            symbolName: "building.columns",
            openingBalance: 50_000,
            balanceStartDate: Self.fixedNow
        )
    }

    private func makeDebtPayment() -> DebtPayment {
        DebtPayment(
            debtID: UUID(),
            amount: 1_500,
            paidAt: Self.fixedNow,
            dueDate: Self.fixedNow.addingTimeInterval(86_400),
            nextDueDate: Self.fixedNow.addingTimeInterval(172_800),
            recordedAt: Self.fixedNow.addingTimeInterval(60)
        )
    }

    @Test func exportHoldsRecordsPairsAndTime() async throws {
        let coder = FakeBackupCoder()

        let contents = try await makeExport(records: FakeRecordsRepository(records), coder: coder)()

        let backup = try coder.decode(contents)
        #expect(backup.records == records)
        #expect(backup.dismissedTransferPairs == [pair])
        #expect(backup.exportedAt == Self.fixedNow)
        #expect(backup.appVersion == Self.appVersion)
    }

    @Test func exportFailsWhenTheFileReadsBackDifferently() async {
        let other = Backup(
            records: OutfloRecords(),
            dismissedTransferPairs: [],
            exportedAt: Self.fixedNow,
            appVersion: Self.appVersion
        )
        let export = makeExport(records: FakeRecordsRepository(records), coder: FakeBackupCoder(readsBack: other))

        await #expect(throws: BackupError.verificationFailed) {
            try await export()
        }
    }

    @Test func failedExportDoesNotBlockIntake() async throws {
        let transactions = FakeTransactionRepository()
        let queue = SerialQueue()
        let other = Backup(
            records: OutfloRecords(),
            dismissedTransferPairs: [],
            exportedAt: Self.fixedNow,
            appVersion: Self.appVersion
        )
        let export = makeExport(records: FakeRecordsRepository(records), coder: FakeBackupCoder(readsBack: other), queue: queue)
        await #expect(throws: BackupError.verificationFailed) {
            try await export()
        }

        let result = try await makeIntake(transactions: transactions, queue: queue)(makeNotification())

        let stored = await transactions.all()
        let transaction = try #require(stored.first)
        #expect(result == .stored(transaction))
    }

    @Test(.timeLimit(.minutes(1))) func exportWaitsForIntake() async throws {
        let transactions = FakeTransactionRepository()
        let gate = Gate()
        let queue = SerialQueue()
        let coder = FakeBackupCoder()
        let intake = makeIntake(transactions: GatedSaveTransactionRepository(base: transactions, gate: gate), queue: queue)
        let export = makeExport(records: FakeRecordsRepository(transactions: transactions), coder: coder, queue: queue)
        let notification = makeNotification()

        let logging = Task { try await intake(notification) }
        await gate.waitUntilReached()
        let exportFinished = CompletionFlag()
        let exporting = Task {
            let contents = try await export()
            await exportFinished.set()
            return contents
        }
        // The save stays held until the export is in line behind it, or has wrongly finished without waiting.
        while await queue.submittedCount < 2, await !exportFinished.isSet {
            await Task.yield()
        }
        await gate.open()

        _ = try await logging.value
        let backup = try coder.decode(try await exporting.value)
        #expect(backup.records.transactions.map(\.rawText) == ["Kamu belanja"])
    }

    @Test func statusHoldsWhenTheSafetyCopyWasMade() {
        let savedAt = Self.fixedNow.addingTimeInterval(-3_600)
        let getBackupStatus = GetBackupStatus(
            history: FakeExportHistoryRepository(),
            safetyCopies: FakeSafetyCopyStore(current: Data("old".utf8), savedAt: savedAt)
        )

        #expect(getBackupStatus() == BackupStatus(lastExportedAt: nil, safetyCopySavedAt: savedAt))
    }

    @Test func previewComparesTheFileWithTheCurrentData() async throws {
        let coder = FakeBackupCoder()
        let backup = makeBackup(makeRecordsOfEveryKind())

        let preview = try await makePreview(records: FakeRecordsRepository(records), coder: coder)(.file(coder.encode(backup)))

        #expect(preview.backup == backup)
        #expect(preview.current.records == records)
        #expect(preview.current.dismissedTransferPairs == [pair])
        #expect(preview.current.exportedAt == Self.fixedNow)
        #expect(preview.current.appVersion == Self.appVersion)
        #expect(
            preview.backupCounts
                == BackupCounts(transactions: 2, categories: 1, wallets: 3, debts: 4, moneyOwed: 5, fixedAssets: 6)
        )
        #expect(
            preview.currentCounts
                == BackupCounts(transactions: 2, categories: 1, wallets: 0, debts: 0, moneyOwed: 0, fixedAssets: 0)
        )
    }

    @Test func countsRecordsMissingFromTheFile() async throws {
        let phone = OutfloRecords(
            transactions: records.transactions + (1...3).map { TransactionFixtures.make(amount: Decimal($0 * 100)) },
            categories: records.categories,
            categoryRules: [CategoryRule(label: "Warung", kind: .expense, categoryID: UUID())],
            wallets: [makeWallet(name: "Extra")],
            debtPayments: [makeDebtPayment()]
        )

        let preview = try await makePreview(records: FakeRecordsRepository(phone), coder: FakeBackupCoder())(
            .checked(makeBackup(records))
        )

        #expect(preview.missingCount == 4)
    }

    @Test func everyListedKindCanBeMissing() async throws {
        let preview = try await makePreview(records: FakeRecordsRepository(makeRecordsOfEveryKind()), coder: FakeBackupCoder())(
            .checked(makeBackup(OutfloRecords()))
        )

        #expect(preview.missingCount == 21)
    }

    @Test func sameDataMissesNothing() async throws {
        let coder = FakeBackupCoder()
        let phone = FakeRecordsRepository(makeRecordsOfEveryKind())
        let contents = try await makeExport(records: phone, coder: coder)()

        let preview = try await makePreview(records: phone, coder: coder)(.file(contents))

        #expect(preview.missingCount == 0)
        #expect(preview.currentCounts == preview.backupCounts)
        #expect(preview.backup.hasSameData(as: preview.current))
    }

    @Test func emptyPhoneHasNoCurrentCounts() async throws {
        let preview = try await makePreview(records: FakeRecordsRepository(OutfloRecords()), coder: FakeBackupCoder())(
            .checked(makeBackup(records))
        )

        #expect(preview.currentCounts == nil)
        #expect(preview.missingCount == 0)
    }

    @Test func oneNotificationIsNotAnEmptyPhone() async throws {
        let phone = OutfloRecords(transactions: [TransactionFixtures.make()])

        let preview = try await makePreview(records: FakeRecordsRepository(phone), coder: FakeBackupCoder())(
            .checked(makeBackup(records))
        )

        #expect(
            preview.currentCounts
                == BackupCounts(transactions: 1, categories: 0, wallets: 0, debts: 0, moneyOwed: 0, fixedAssets: 0)
        )
        #expect(preview.missingCount == 1)
    }

    @Test func previewChangesNothing() async throws {
        let coder = FakeBackupCoder()
        let phone = FakeRecordsRepository(records)
        let dismissals = FakeTransferDismissalRepository([pair])
        let oldCopy = Data("old".utf8)
        let safetyCopies = FakeSafetyCopyStore(current: oldCopy)
        let settings = FakeSettingsRepository()
        let preview = PreviewRestore(
            records: phone,
            dismissals: dismissals,
            coder: coder,
            safetyCopies: safetyCopies,
            settings: settings,
            queue: SerialQueue(),
            appVersion: Self.appVersion,
            now: { Self.fixedNow }
        )

        await #expect(throws: BackupError.unreadable) {
            try await preview(.file(Data("not a backup".utf8)))
        }
        _ = try await preview(.file(coder.encode(makeBackup(makeRecordsOfEveryKind()))))

        #expect(await phone.all() == records)
        #expect(dismissals.dismissedPairs() == [pair])
        #expect(safetyCopies.current() == oldCopy)
        #expect(try safetyCopies.staged() == nil)
        #expect(settings.load() == .defaults)
    }

    @Test func safetyCopyPreview() async throws {
        let coder = FakeBackupCoder()
        let backup = makeBackup(makeRecordsOfEveryKind())
        let safetyCopies = FakeSafetyCopyStore(current: coder.encode(backup))

        let preview = try await makePreview(
            records: FakeRecordsRepository(records),
            coder: coder,
            safetyCopies: safetyCopies
        )(.safetyCopy)

        #expect(preview.backup == backup)
        #expect(preview.current.records == records)
    }

    @Test func safetyCopyPreviewWithoutACopyIsNotFound() async {
        let preview = makePreview(records: FakeRecordsRepository(records), coder: FakeBackupCoder())

        await #expect(throws: DomainError.notFound) {
            try await preview(.safetyCopy)
        }
    }

    @Test(.timeLimit(.minutes(1))) func previewWaitsForIntake() async throws {
        let transactions = FakeTransactionRepository()
        let gate = Gate()
        let queue = SerialQueue()
        let intake = makeIntake(transactions: GatedSaveTransactionRepository(base: transactions, gate: gate), queue: queue)
        let preview = makePreview(
            records: FakeRecordsRepository(transactions: transactions),
            coder: FakeBackupCoder(),
            queue: queue
        )
        let backup = makeBackup(OutfloRecords())
        let notification = makeNotification()

        let logging = Task { try await intake(notification) }
        await gate.waitUntilReached()
        let previewFinished = CompletionFlag()
        let previewing = Task {
            let result = try await preview(.checked(backup))
            await previewFinished.set()
            return result
        }
        // The save stays held until the preview is in line behind it, or has wrongly finished without waiting.
        while await queue.submittedCount < 2, await !previewFinished.isSet {
            await Task.yield()
        }
        await gate.open()

        _ = try await logging.value
        let result = try await previewing.value
        #expect(result.missingCount == 1)
    }

    @Test func recordExportSetsTheDate() {
        let history = FakeExportHistoryRepository()
        let getBackupStatus = GetBackupStatus(history: history, safetyCopies: FakeSafetyCopyStore())
        #expect(getBackupStatus() == BackupStatus(lastExportedAt: nil))

        RecordExport(history: history, now: { Self.fixedNow })()

        #expect(getBackupStatus() == BackupStatus(lastExportedAt: Self.fixedNow))
    }
}
