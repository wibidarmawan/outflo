//
//  RestoreIntakeTests.swift
//  DataTests
//
//  Created by Wibi Darmawan on 25/12/26.
//

@testable import Data
@testable import Domain
import Foundation
import SwiftData
import Testing

/// Restoring and logging notifications on one store and one queue, as the app does.
@Suite struct RestoreIntakeTests {
    /// Has a fraction of a second, which the duplicate check compares exactly.
    private static let notificationDate = Date(timeIntervalSinceReferenceDate: 788_000_000.654321)
    private static let fixedNow = notificationDate.addingTimeInterval(5)

    private let container: ModelContainer
    private let defaults: UserDefaults
    private let queue = SerialQueue()
    private let directory = URL.temporaryDirectory.appending(path: "RestoreIntakeTests-\(UUID().uuidString)")
    private let notification = IncomingNotification(
        title: IntakeRules.transactionTitle,
        body: "You spent IDR 7,500.50 at Groceries.",
        date: notificationDate
    )

    init() throws {
        container = try OutfloStore.makeContainer(inMemory: true)
        defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
    }

    private var records: SwiftDataRecordsRepository { SwiftDataRecordsRepository(modelContainer: container) }
    private var safetyCopies: FileSafetyCopyStore { FileSafetyCopyStore(directory: directory) }
    private var dismissals: UserDefaultsTransferDismissalRepository {
        UserDefaultsTransferDismissalRepository(defaults: defaults)
    }

    private func makeIntake() -> LogTransactionFromNotification {
        LogTransactionFromNotification(
            transactions: SwiftDataTransactionRepository(modelContainer: container),
            categories: SwiftDataCategoryRepository(modelContainer: container),
            categoryRules: SwiftDataCategoryRuleRepository(modelContainer: container),
            wallets: SwiftDataWalletRepository(modelContainer: container),
            intakeStatus: UserDefaultsIntakeStatusRepository(defaults: defaults),
            bankParsers: [BCANotificationParser()],
            genericReader: GenericNotificationReader(),
            now: { Self.fixedNow },
            queue: queue
        )
    }

    private func preview(_ source: RestoreSource) async throws -> RestorePreview {
        try await PreviewRestore(
            records: records,
            dismissals: dismissals,
            coder: JSONBackupCoder(),
            safetyCopies: safetyCopies,
            settings: UserDefaultsSettingsRepository(defaults: defaults),
            queue: queue,
            appVersion: "1.0",
            now: { Self.fixedNow }
        )(source)
    }

    private func makeRestore(records: any RecordsRepository) -> RestoreBackup {
        RestoreBackup(
            records: records,
            dismissals: dismissals,
            coder: JSONBackupCoder(),
            safetyCopies: safetyCopies,
            settings: UserDefaultsSettingsRepository(defaults: defaults),
            queue: queue,
            appVersion: "1.0",
            now: { Self.fixedNow }
        )
    }

    @Test(.timeLimit(.minutes(1))) func notificationDuringARestoreLandsInTheNewData() async throws {
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = BackupFixtures.full
        let preview = try await preview(.checked(file))
        let hold = Hold()
        let restore = makeRestore(records: HeldRecordsRepository(base: records, hold: hold))
        let intake = makeIntake()
        let submittedBefore = await queue.submittedCount

        let restoring = Task { try await restore(preview) }
        await hold.waitUntilReached()
        let intakeFinished = Flag()
        let logging = Task { [notification] in
            let result = try await intake(notification)
            await intakeFinished.set()
            return result
        }
        // The replacement stays held until the notification is in line behind it, or was wrongly stored without waiting.
        while await queue.submittedCount < submittedBefore + 2, await !intakeFinished.isSet {
            await Task.yield()
        }
        await hold.release()

        #expect(try await restoring.value == .restored)
        guard case .stored(let logged) = try await logging.value else {
            Issue.record("Expected the notification to be stored")
            return
        }
        let expected = OutfloRecords(transactions: file.records.transactions + [logged])
        #expect(try await records.all().transactions == expected.transactions)
        #expect(logged.amount == Decimal(string: "7500.5"))
    }

    @Test func sameNotificationIsStillADuplicateAfterARestore() async throws {
        defer { try? FileManager.default.removeItem(at: directory) }
        let intake = makeIntake()
        guard case .stored(let logged) = try await intake(notification) else {
            Issue.record("Expected the notification to be stored")
            return
        }
        let coder = JSONBackupCoder()
        let contents = try await ExportBackup(
            records: records, dismissals: dismissals, coder: coder, queue: queue, appVersion: "1.0", now: { Self.fixedNow }
        )()
        try await SwiftDataTransactionRepository(modelContainer: container).delete(id: logged.id)

        let result = try await makeRestore(records: records)(preview(.file(contents)))

        #expect(result == .restored)
        #expect(try await intake(notification) == .ignoredDuplicate)
        #expect(try await records.all().transactions == [logged])
    }
}

// MARK: - Helpers

/// Holds a replacement until the test lets it go.
private actor Hold {
    private var isReleased = false
    private var isReached = false
    private var held: [CheckedContinuation<Void, Never>] = []
    private var watchers: [CheckedContinuation<Void, Never>] = []

    func pass() async {
        isReached = true
        watchers.forEach { $0.resume() }
        watchers = []
        guard !isReleased else { return }
        await withCheckedContinuation { held.append($0) }
    }

    func waitUntilReached() async {
        guard !isReached else { return }
        await withCheckedContinuation { watchers.append($0) }
    }

    func release() {
        isReleased = true
        held.forEach { $0.resume() }
        held = []
    }
}

/// Set once a piece of work has finished.
private actor Flag {
    private(set) var isSet = false

    func set() {
        isSet = true
    }
}

/// The real records, whose replacement waits at `hold`.
private struct HeldRecordsRepository: RecordsRepository {
    let base: SwiftDataRecordsRepository
    let hold: Hold

    func all() async throws -> OutfloRecords {
        try await base.all()
    }

    func replaceAll(with records: OutfloRecords) async throws {
        await hold.pass()
        try await base.replaceAll(with: records)
    }
}
