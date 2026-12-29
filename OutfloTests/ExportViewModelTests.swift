//
//  ExportViewModelTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Data
import Domain
import Foundation
import SwiftData
import Testing
@testable import Outflo

@MainActor
@Suite struct ExportViewModelTests {
    // MARK: - Fixtures

    /// 01:30 on 25 December in Jakarta, while it is still the 24th in UTC.
    private nonisolated static let exportTime = Date(timeIntervalSince1970: 1_798_137_000)
    private static let savedFile = URL(filePath: "/Outflo.json")

    private let store: ModelContainer
    private let defaults: UserDefaults
    /// Keeps the Simulator app's real safety copy out of the tests; made only when a copy is staged.
    private let safetyCopyDirectory = URL.temporaryDirectory.appending(path: "ExportViewModelTests-\(UUID().uuidString)")

    init() throws {
        store = try OutfloStore.makeContainer(inMemory: true)
        defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
    }

    private func makeContainer(storeFailed: Bool = false, calendar: Calendar = .autoupdatingCurrent) -> AppContainer {
        AppContainer(
            store: store, defaults: defaults, storeFailed: storeFailed, calendar: calendar,
            safetyCopyDirectory: safetyCopyDirectory, now: { Self.exportTime }
        )
    }

    /// A ViewModel that exports what `records` returns instead of the store.
    private func makeViewModel(records: any RecordsRepository) -> ExportViewModel {
        let container = makeContainer()
        return ExportViewModel(
            exportBackup: ExportBackup(
                records: records,
                dismissals: UserDefaultsTransferDismissalRepository(defaults: defaults),
                coder: JSONBackupCoder(),
                queue: SerialQueue(),
                appVersion: "1.0",
                now: { Self.exportTime }
            ),
            recordExport: container.recordExport,
            getBackupStatus: container.getBackupStatus,
            storeFailed: false,
            calendar: container.calendar,
            now: container.now
        )
    }

    // MARK: - Preparing

    @Test func prepareShowsTheSaveScreen() async throws {
        let container = makeContainer()
        let wallet = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 250_000)
        try await container.applyCategoryPresets(CategoryPresets.defaultSelection)
        let viewModel = container.makeExportViewModel()

        await viewModel.prepare()

        let document = try #require(viewModel.document)
        let backup = try JSONBackupCoder().decode(document.contents)
        #expect(backup.records.wallets == [wallet])
        #expect(try await backup.records == SwiftDataRecordsRepository(modelContainer: store).all())
        #expect(viewModel.isShowingExporter)
        #expect(!viewModel.isPreparing)
    }

    @Test func exportAfterCancelHoldsCurrentData() async throws {
        let container = makeContainer()
        let viewModel = container.makeExportViewModel()
        await viewModel.prepare()

        viewModel.isShowingExporter = false

        #expect(viewModel.document == nil)
        #expect(viewModel.lastExportedAt == nil)

        let wallet = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 250_000)
        await viewModel.prepare()

        let document = try #require(viewModel.document)
        #expect(try JSONBackupCoder().decode(document.contents).records.wallets == [wallet])
        #expect(viewModel.isShowingExporter)
    }

    /// The time limit turns a second export, which would wait for the held one, into a failure.
    @Test(.timeLimit(.minutes(1))) func secondTapWhilePreparingDoesNothing() async {
        let records = HeldRecordsRepository()
        let viewModel = makeViewModel(records: records)
        let firstTap = Task { await viewModel.prepare() }
        while !viewModel.isPreparing {
            await Task.yield()
        }

        await viewModel.prepare()

        #expect(viewModel.isPreparing)
        #expect(!viewModel.isShowingExporter)
        await records.release()
        await firstTap.value
        #expect(await records.readCount == 1)
        #expect(viewModel.isShowingExporter)
    }

    @Test func failedPreparationShowsTheFailure() async {
        let viewModel = makeViewModel(records: FailingRecordsRepository())

        await viewModel.prepare()

        #expect(viewModel.isShowingFailure)
        #expect(!viewModel.isShowingExporter)
        #expect(!viewModel.isPreparing)
        #expect(viewModel.document == nil)
    }

    @Test func unavailableOnTheFallbackStore() async {
        let viewModel = makeContainer(storeFailed: true).makeExportViewModel()

        await viewModel.prepare()

        #expect(!viewModel.isAvailable)
        #expect(viewModel.document == nil)
        #expect(!viewModel.isShowingExporter)
    }

    // MARK: - Saving

    @Test func dateChangesOnlyAfterSaving() async {
        let container = makeContainer()
        let viewModel = container.makeExportViewModel()
        viewModel.load()
        await viewModel.prepare()
        #expect(viewModel.lastExportedAt == nil)

        viewModel.isShowingExporter = false
        viewModel.finish(.success(Self.savedFile))

        #expect(viewModel.lastExportedAt == Self.exportTime)
        #expect(!viewModel.isShowingFailure)
        let reopened = container.makeExportViewModel()
        reopened.load()
        #expect(reopened.lastExportedAt == Self.exportTime)
    }

    @Test func failedSaveKeepsTheDate() async {
        let earlierExport = Date(timeIntervalSince1970: 1_797_000_000)
        UserDefaultsExportHistoryRepository(defaults: defaults).recordExport(at: earlierExport)
        let viewModel = makeContainer().makeExportViewModel()
        viewModel.load()
        await viewModel.prepare()

        viewModel.isShowingExporter = false
        viewModel.finish(.failure(CocoaError(.fileWriteOutOfSpace)))

        #expect(viewModel.isShowingFailure)
        #expect(viewModel.lastExportedAt == earlierExport)
    }

    // MARK: - Safety copy

    @Test func safetyCopyDateFollowsARestore() async throws {
        defer { try? FileManager.default.removeItem(at: safetyCopyDirectory) }
        let container = makeContainer()
        let viewModel = container.makeExportViewModel()
        viewModel.load()
        #expect(viewModel.safetyCopySavedAt == nil)
        let emptyExport = try await container.exportBackup()
        _ = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 250_000)

        let result = try await container.restoreBackup(container.previewRestore(.file(emptyExport)))
        #expect(result == .restored)
        viewModel.load()

        let savedAt = try #require(viewModel.safetyCopySavedAt)
        #expect(savedAt == FileSafetyCopyStore(directory: safetyCopyDirectory).savedAt())
        #expect(viewModel.lastExportedAt == nil)
    }

    // MARK: - Filename

    /// The iPhone's own calendar may not be Gregorian, and the app may be in Indonesian.
    @Test(arguments: [Calendar.Identifier.gregorian, .buddhist])
    func filenameUsesTheDay(identifier: Calendar.Identifier) throws {
        var calendar = Calendar(identifier: identifier)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Jakarta"))
        let container = makeContainer(calendar: calendar)
        container.makeSettingsStore().update { $0.language = .indonesian }

        #expect(container.makeExportViewModel().filename == "Outflo 2026-12-25")
    }
}

// MARK: - Fakes

/// Holds every read until `release()`, so a test can act while an export is being prepared.
private actor HeldRecordsRepository: RecordsRepository {
    private(set) var readCount = 0
    private var isReleased = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    func all() async throws -> OutfloRecords {
        readCount += 1
        if !isReleased {
            await withCheckedContinuation { waiting.append($0) }
        }
        return OutfloRecords()
    }

    /// Exporting never replaces anything.
    func replaceAll(with records: OutfloRecords) {}

    /// Lets the held reads and all later ones finish.
    func release() {
        isReleased = true
        waiting.forEach { $0.resume() }
        waiting = []
    }
}

/// A store whose records can't be read.
private struct FailingRecordsRepository: RecordsRepository {
    struct ReadFailure: Error {}

    func all() async throws -> OutfloRecords {
        throw ReadFailure()
    }

    func replaceAll(with records: OutfloRecords) throws {
        throw ReadFailure()
    }
}
