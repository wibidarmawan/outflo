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

    @Test func recordExportSetsTheDate() {
        let history = FakeExportHistoryRepository()
        let getBackupStatus = GetBackupStatus(history: history)
        #expect(getBackupStatus() == BackupStatus(lastExportedAt: nil))

        RecordExport(history: history, now: { Self.fixedNow })()

        #expect(getBackupStatus() == BackupStatus(lastExportedAt: Self.fixedNow))
    }
}
