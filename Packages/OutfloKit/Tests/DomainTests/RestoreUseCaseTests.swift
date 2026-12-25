//
//  RestoreUseCaseTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct RestoreUseCaseTests {
    private struct SaveFailure: Error {}

    /// Where a failing restore gets its backup from.
    enum Source: CaseIterable {
        case file, safetyCopy
    }

    private static let fixedNow = Date(timeIntervalSince1970: 1_800_000_000)
    private static let appVersion = "1.2"

    /// What the phone holds before a restore.
    private let phoneBackup = Backup(
        records: OutfloRecords(
            transactions: [TransactionFixtures.make(amount: 10_000), TransactionFixtures.make(amount: 25_000)],
            categories: [Category(name: "Food", origin: .user, colorKey: .orange, symbolName: "fork.knife")]
        ),
        dismissedTransferPairs: [TransferPair(outgoingID: UUID(), incomingID: UUID())],
        exportedAt: fixedNow,
        appVersion: appVersion
    )
    /// What a picked file holds.
    private let fileBackup = Backup(
        records: OutfloRecords(
            transactions: [TransactionFixtures.make(amount: 7_000)],
            categories: [
                Category(name: "Salary", origin: .user, colorKey: .green, symbolName: "banknote", kind: .income),
                Category(name: "Pets", origin: .user, colorKey: .pink, symbolName: "pawprint"),
            ],
            categoryRules: [CategoryRule(label: "Petshop", kind: .expense, categoryID: UUID())]
        ),
        dismissedTransferPairs: [TransferPair(outgoingID: UUID(), incomingID: UUID())],
        exportedAt: fixedNow.addingTimeInterval(-86_400),
        appVersion: "1.1"
    )
    /// What the safety copy of an earlier restore holds.
    private let olderBackup = Backup(
        records: OutfloRecords(transactions: (1...3).map { TransactionFixtures.make(amount: Decimal($0 * 100)) }),
        dismissedTransferPairs: [],
        exportedAt: fixedNow.addingTimeInterval(-172_800),
        appVersion: "1.0"
    )
    private let emptyBackup = Backup(
        records: OutfloRecords(),
        dismissedTransferPairs: [],
        exportedAt: fixedNow,
        appVersion: appVersion
    )

    // MARK: - Restoring

    @Test func restoreReplacesRecordsAndPairs() async throws {
        let phone = Phone(holding: phoneBackup, safetyCopy: olderBackup)

        let result = try await phone.restore(phone.preview(.checked(fileBackup)))

        #expect(result == .restored)
        #expect(try await phone.backup().hasSameData(as: fileBackup))
        #expect(try phone.safetyCopy() == phoneBackup)
        #expect(try phone.safetyCopies.staged() == nil)
    }

    @Test func oldDataIsStagedBeforeAnythingIsReplaced() async throws {
        let phone = Phone(holding: phoneBackup, safetyCopy: olderBackup)
        let preview = try await phone.preview(.checked(fileBackup))
        let records = InterceptedRecordsRepository(base: phone.records, beforeReplacing: { [phoneBackup, olderBackup] () async throws in
            #expect(try phone.stagedCopy() == phoneBackup)
            #expect(try phone.safetyCopy() == olderBackup)
            #expect(phone.dismissals.dismissedPairs() == phoneBackup.dismissedTransferPairs)
            #expect(phone.settings.load() == .defaults)
        })

        #expect(try await phone.restore(preview, records: records) == .restored)
    }

    @Test func pairsAndSetupAreReplacedBeforePromoting() async throws {
        let phone = Phone(holding: phoneBackup, safetyCopy: olderBackup)
        let preview = try await phone.preview(.checked(fileBackup))
        var promotions = 0
        phone.safetyCopies.beforePromoting = {
            promotions += 1
            #expect(phone.dismissals.dismissedPairs() == fileBackup.dismissedTransferPairs)
            expectSetupDone(on: phone)
        }

        #expect(try await phone.restore(preview) == .restored)

        #expect(promotions == 1)
    }

    @Test func restoringTheSafetyCopyTwiceGivesTheFirstDataBack() async throws {
        let phone = Phone(holding: phoneBackup, safetyCopy: olderBackup)

        #expect(try await phone.restore(phone.preview(.safetyCopy)) == .restored)
        #expect(try await phone.backup().hasSameData(as: olderBackup))
        #expect(try await phone.restore(phone.preview(.safetyCopy)) == .restored)

        #expect(try await phone.backup().hasSameData(as: phoneBackup))
        #expect(try #require(try phone.safetyCopy()).hasSameData(as: olderBackup))
    }

    @Test func changedDataAsksAgain() async throws {
        let phone = Phone(holding: phoneBackup, safetyCopy: olderBackup)
        let preview = try await phone.preview(.checked(fileBackup))
        let added = OutfloRecords(
            transactions: phoneBackup.records.transactions + [TransactionFixtures.make(amount: 99_000)],
            categories: phoneBackup.records.categories
        )
        await phone.records.replaceAll(with: added)

        let result = try await phone.restore(preview)

        guard case .changed(let newPreview) = result else {
            Issue.record("Expected a new preview, got \(result)")
            return
        }
        #expect(newPreview.backup == fileBackup)
        #expect(newPreview.currentCounts?.transactions == 3)
        #expect(newPreview.missingCount == 4)
        #expect(await phone.records.all() == added)
        #expect(phone.dismissals.dismissedPairs() == phoneBackup.dismissedTransferPairs)
        #expect(phone.settings.load() == .defaults)
        #expect(try phone.safetyCopy() == olderBackup)
        #expect(try phone.safetyCopies.staged() == nil)
        #expect(try await phone.restore(newPreview) == .restored)
    }

    @Test(arguments: [true, false]) func emptyPhoneKeepsTheOldCopy(hasOldCopy: Bool) async throws {
        let phone = Phone(holding: emptyBackup, safetyCopy: hasOldCopy ? olderBackup : nil)

        let result = try await phone.restore(phone.preview(.checked(fileBackup)))

        #expect(result == .restored)
        #expect(try await phone.backup().hasSameData(as: fileBackup))
        #expect(try phone.safetyCopy() == (hasOldCopy ? olderBackup : nil))
        #expect(try phone.safetyCopies.staged() == nil)
    }

    @Test func restoreMarksSetupDone() async throws {
        let phone = Phone(holding: phoneBackup)
        var settings = AppSettings.defaults
        settings.language = .indonesian
        settings.hidesAmounts = true
        phone.settings.save(settings)

        _ = try await phone.restore(phone.preview(.checked(fileBackup)))

        settings.hasCompletedWalletSetup = true
        settings.hasCompletedCategorySetup = true
        #expect(phone.settings.load() == settings)
    }

    // MARK: - Failures

    @Test(arguments: Source.allCases) func failedStagingChangesNothing(source: Source) async throws {
        let phone = Phone(holding: phoneBackup, safetyCopy: olderBackup)
        let preview = try await phone.preview(restoreSource(source))
        phone.safetyCopies.failing = [.stage]

        await #expect(throws: FakeSafetyCopyStore.Failure.self) {
            try await phone.restore(preview)
        }

        try await expectNothingChanged(on: phone)
    }

    @Test(arguments: Source.allCases) func failedReplaceChangesNothing(source: Source) async throws {
        let phone = Phone(holding: phoneBackup, safetyCopy: olderBackup)
        let preview = try await phone.preview(restoreSource(source))
        let records = InterceptedRecordsRepository(base: phone.records, beforeReplacing: { throw SaveFailure() })

        await #expect(throws: SaveFailure.self) {
            try await phone.restore(preview, records: records)
        }

        try await expectNothingChanged(on: phone)
    }

    @Test func stagedCopyThatReadsBackDifferentlyChangesNothing() async throws {
        let phone = Phone(holding: phoneBackup, safetyCopy: olderBackup)
        let preview = try await phone.preview(.checked(fileBackup))

        await #expect(throws: BackupError.verificationFailed) {
            try await phone.restore(preview, coder: FakeBackupCoder(readsBack: fileBackup))
        }

        try await expectNothingChanged(on: phone)
    }

    @Test func failedDiscardKeepsTheFirstErrorAndSettlesLater() async throws {
        let phone = Phone(holding: phoneBackup, safetyCopy: olderBackup)
        let preview = try await phone.preview(.checked(fileBackup))
        let records = InterceptedRecordsRepository(base: phone.records, beforeReplacing: { throw SaveFailure() })
        phone.safetyCopies.failing = [.discard]

        await #expect(throws: SaveFailure.self) {
            try await phone.restore(preview, records: records)
        }
        #expect(try phone.stagedCopy() == phoneBackup)
        phone.safetyCopies.failing = []
        try await phone.settle()

        try await expectNothingChanged(on: phone)
    }

    @Test func failedPromotionIsStillARestoreAndSettlesLater() async throws {
        let phone = Phone(holding: phoneBackup, safetyCopy: olderBackup)
        let preview = try await phone.preview(.checked(fileBackup))
        phone.safetyCopies.failing = [.promote]

        #expect(try await phone.restore(preview) == .restored)
        #expect(try await phone.backup().hasSameData(as: fileBackup))
        expectSetupDone(on: phone)
        #expect(try phone.safetyCopy() == olderBackup)
        #expect(try phone.stagedCopy() == phoneBackup)
        phone.safetyCopies.failing = []
        try await phone.settle()

        #expect(try phone.safetyCopy() == phoneBackup)
        #expect(try phone.safetyCopies.staged() == nil)
    }

    /// The staged copy of the first restore is the only place its data is left, so the second must not write over it.
    @Test func failedRestoreKeepsTheCopyAnEarlierOneLeftStaged() async throws {
        let phone = Phone(holding: phoneBackup, safetyCopy: olderBackup)
        phone.safetyCopies.failing = [.promote]
        _ = try await phone.restore(phone.preview(.checked(fileBackup)))
        let preview = try await phone.preview(.checked(emptyBackup))

        await #expect(throws: FakeSafetyCopyStore.Failure.self) {
            try await phone.restore(preview)
        }
        #expect(try phone.stagedCopy() == phoneBackup)

        phone.safetyCopies.failing = [.stage]
        await #expect(throws: FakeSafetyCopyStore.Failure.self) {
            try await phone.restore(preview)
        }
        #expect(try phone.safetyCopy() == phoneBackup)
        #expect(try await phone.backup().hasSameData(as: fileBackup))
    }

    // MARK: - Previewing with a copy left staged

    @Test func safetyCopyAfterAFailedPromotionIsTheDataBeforeThatRestore() async throws {
        let phone = Phone(holding: phoneBackup, safetyCopy: olderBackup)
        phone.safetyCopies.failing = [.promote]
        #expect(try await phone.restore(phone.preview(.checked(fileBackup))) == .restored)
        phone.safetyCopies.failing = []

        let preview = try await phone.preview(.safetyCopy)
        #expect(preview.backup == phoneBackup)
        #expect(try await phone.restore(preview) == .restored)

        #expect(try await phone.backup().hasSameData(as: phoneBackup))
        #expect(try #require(try phone.safetyCopy()).hasSameData(as: fileBackup))
        #expect(try phone.safetyCopies.staged() == nil)
    }

    @Test(arguments: Source.allCases) func previewFailsWhenSettlingFails(source: Source) async throws {
        let phone = Phone(holding: fileBackup, safetyCopy: olderBackup, staged: phoneBackup)
        phone.safetyCopies.failing = [.promote]
        let restoreSource: RestoreSource = switch source {
        case .file: .file(phone.coder.encode(olderBackup))
        case .safetyCopy: .safetyCopy
        }

        await #expect(throws: FakeSafetyCopyStore.Failure.self) {
            try await phone.preview(restoreSource)
        }

        #expect(try phone.stagedCopy() == phoneBackup)
        #expect(try phone.safetyCopy() == olderBackup)
    }

    @Test func refreshingAPreviewDoesNotSettle() async throws {
        let phone = Phone(holding: fileBackup, safetyCopy: olderBackup, staged: phoneBackup)

        _ = try await phone.preview(.checked(fileBackup))

        #expect(try phone.stagedCopy() == phoneBackup)
        #expect(try phone.safetyCopy() == olderBackup)
    }

    // MARK: - Settling

    @Test(.timeLimit(.minutes(1))) func settlingWaitsForARunningRestore() async throws {
        let phone = Phone(holding: phoneBackup, safetyCopy: olderBackup)
        let preview = try await phone.preview(.checked(fileBackup))
        let gate = Gate()
        let records = InterceptedRecordsRepository(base: phone.records, beforeReplacing: { await gate.pass() })
        let submittedBefore = await phone.queue.submittedCount

        let restoring = Task { try await phone.restore(preview, records: records) }
        await gate.waitUntilReached()
        let settlingFinished = CompletionFlag()
        let settling = Task {
            try await phone.settle()
            await settlingFinished.set()
        }
        // The replacement stays held until settling is in line behind it, or has wrongly finished without waiting.
        while await phone.queue.submittedCount < submittedBefore + 2, await !settlingFinished.isSet {
            await Task.yield()
        }
        await gate.open()

        #expect(try await restoring.value == .restored)
        try await settling.value
        #expect(try phone.safetyCopy() == phoneBackup)
        #expect(try phone.safetyCopies.staged() == nil)
    }

    @Test func settlingMarksSetupDoneBeforePromoting() async throws {
        let phone = Phone(holding: fileBackup, safetyCopy: olderBackup, staged: phoneBackup)
        var promotions = 0
        phone.safetyCopies.beforePromoting = {
            promotions += 1
            expectSetupDone(on: phone)
        }

        try await phone.settle()

        #expect(promotions == 1)
    }

    @Test func settleAfterACrashBeforeSaving() async throws {
        let phone = Phone(holding: phoneBackup, safetyCopy: olderBackup, staged: phoneBackup)

        try await phone.settle()

        try await expectNothingChanged(on: phone)
    }

    /// The pairs are still the old ones: the app died before they were replaced.
    @Test func settleAfterACrashAfterSaving() async throws {
        let phone = Phone(holding: phoneBackup, safetyCopy: olderBackup, staged: phoneBackup)
        await phone.records.replaceAll(with: fileBackup.records)

        try await phone.settle()

        #expect(await phone.records.all() == fileBackup.records)
        #expect(try phone.safetyCopy() == phoneBackup)
        #expect(try phone.safetyCopies.staged() == nil)
        expectSetupDone(on: phone)
    }

    @Test func settleOnAPhoneThatWasEmpty() async throws {
        let phone = Phone(holding: fileBackup, safetyCopy: olderBackup, staged: emptyBackup)

        try await phone.settle()

        #expect(try await phone.backup().hasSameData(as: fileBackup))
        #expect(try phone.safetyCopy() == olderBackup)
        #expect(try phone.safetyCopies.staged() == nil)
        expectSetupDone(on: phone)
    }

    @Test func settleWithNothingStaged() async throws {
        let phone = Phone(holding: phoneBackup, safetyCopy: olderBackup)

        try await phone.settle()

        try await expectNothingChanged(on: phone)
    }

    @Test func settleDiscardsAnUnreadableStagedCopy() async throws {
        let phone = Phone(holding: phoneBackup, safetyCopy: olderBackup)
        try phone.safetyCopies.stage(Data("half a file".utf8))

        try await phone.settle()

        try await expectNothingChanged(on: phone)
    }

    @Test func settleKeepsAStagedCopyFromANewerVersion() async throws {
        let phone = Phone(holding: fileBackup, safetyCopy: olderBackup, staged: phoneBackup)

        await #expect(throws: BackupError.newerVersion) {
            try await phone.settle(coder: FakeBackupCoder(decodingError: .newerVersion))
        }

        #expect(try phone.stagedCopy() == phoneBackup)
        #expect(try phone.safetyCopy() == olderBackup)
        #expect(phone.settings.load() == .defaults)
    }

    @Test func settleKeepsTheStagedCopyWhenReadingFails() async throws {
        let phone = Phone(holding: fileBackup, safetyCopy: olderBackup, staged: phoneBackup)
        let records = InterceptedRecordsRepository(base: phone.records, beforeReading: { throw SaveFailure() })

        await #expect(throws: SaveFailure.self) {
            try await phone.settle(records: records)
        }
        phone.safetyCopies.failing = [.readStaged]
        await #expect(throws: FakeSafetyCopyStore.Failure.self) {
            try await phone.settle()
        }

        phone.safetyCopies.failing = []
        #expect(try phone.stagedCopy() == phoneBackup)
        #expect(try phone.safetyCopy() == olderBackup)
        #expect(phone.settings.load() == .defaults)
    }

    // MARK: - Helpers

    private func restoreSource(_ source: Source) -> RestoreSource {
        switch source {
        case .file: .checked(fileBackup)
        case .safetyCopy: .safetyCopy
        }
    }

    /// Expects a phone that held `phoneBackup` and `olderBackup` to hold them still, with nothing staged.
    private func expectNothingChanged(on phone: Phone) async throws {
        #expect(try await phone.backup() == phoneBackup)
        #expect(phone.settings.load() == .defaults)
        #expect(try phone.safetyCopy() == olderBackup)
        #expect(try phone.safetyCopies.staged() == nil)
    }

    private func expectSetupDone(on phone: Phone) {
        #expect(phone.settings.load().hasCompletedWalletSetup)
        #expect(phone.settings.load().hasCompletedCategorySetup)
    }

    /// Everything a restore reads and changes, in memory.
    private struct Phone {
        let records: FakeRecordsRepository
        let dismissals: FakeTransferDismissalRepository
        let coder = FakeBackupCoder()
        let safetyCopies: FakeSafetyCopyStore
        let settings = FakeSettingsRepository()
        let queue = SerialQueue()

        init(holding backup: Backup, safetyCopy: Backup? = nil, staged: Backup? = nil) {
            records = FakeRecordsRepository(backup.records)
            dismissals = FakeTransferDismissalRepository(backup.dismissedTransferPairs)
            safetyCopies = FakeSafetyCopyStore(current: safetyCopy.map(coder.encode), staged: staged.map(coder.encode))
        }

        func backup() async throws -> Backup {
            try await preview(.checked(Backup(
                records: OutfloRecords(), dismissedTransferPairs: [], exportedAt: fixedNow, appVersion: appVersion
            ))).current
        }

        func safetyCopy() throws -> Backup? {
            try safetyCopies.current().map(coder.decode)
        }

        func stagedCopy() throws -> Backup? {
            try safetyCopies.staged().map(coder.decode)
        }

        func preview(_ source: RestoreSource) async throws -> RestorePreview {
            try await PreviewRestore(
                records: records,
                dismissals: dismissals,
                coder: coder,
                safetyCopies: safetyCopies,
                settings: settings,
                queue: queue,
                appVersion: appVersion,
                now: { fixedNow }
            )(source)
        }

        func restore(
            _ preview: RestorePreview,
            records: (any RecordsRepository)? = nil,
            coder: (any BackupCoding)? = nil
        ) async throws -> RestoreResult {
            try await RestoreBackup(
                records: records ?? self.records,
                dismissals: dismissals,
                coder: coder ?? self.coder,
                safetyCopies: safetyCopies,
                settings: settings,
                queue: queue,
                appVersion: appVersion,
                now: { fixedNow }
            )(preview)
        }

        func settle(records: (any RecordsRepository)? = nil, coder: (any BackupCoding)? = nil) async throws {
            try await SettleInterruptedRestore(
                records: records ?? self.records,
                dismissals: dismissals,
                coder: coder ?? self.coder,
                safetyCopies: safetyCopies,
                settings: settings,
                queue: queue,
                appVersion: appVersion,
                now: { fixedNow }
            )()
        }
    }
}
