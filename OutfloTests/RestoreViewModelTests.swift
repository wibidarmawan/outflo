//
//  RestoreViewModelTests.swift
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
@Suite struct RestoreViewModelTests {
    // MARK: - Fixtures

    private nonisolated static let now = Date(timeIntervalSince1970: 1_798_137_000)

    /// What the picked file holds: two wallets and a category.
    private static let fileBackup = Backup(
        records: OutfloRecords(
            categories: [
                Domain.Category(name: "Pets", origin: .user, colorKey: .pink, symbolName: "pawprint", kind: .expense),
            ],
            wallets: [
                Wallet(
                    name: "Jago", type: .bank, colorKey: .orange, symbolName: "building.columns",
                    openingBalance: 88_000, balanceStartDate: now.addingTimeInterval(-300)
                ),
                Wallet(
                    name: "OVO", type: .ewallet, colorKey: .orchid, symbolName: "iphone",
                    openingBalance: 77_000, balanceStartDate: now.addingTimeInterval(-200)
                ),
            ]
        ),
        dismissedTransferPairs: [TransferPair(outgoingID: UUID(), incomingID: UUID())],
        exportedAt: now.addingTimeInterval(-100),
        appVersion: "0.9"
    )

    /// A picked file that can't be restored.
    enum BadFile: CaseIterable {
        case damaged, newerVersion, missing
    }

    /// What a preview can be opened from.
    enum Source: CaseIterable {
        case goodFile, damagedFile, safetyCopy
    }

    private let store: ModelContainer
    private let defaults: UserDefaults
    /// Holds the picked files and the safety copy of one test.
    private let directory = URL.temporaryDirectory.appending(path: "RestoreViewModelTests-\(UUID().uuidString)")

    init() throws {
        store = try OutfloStore.makeContainer(inMemory: true)
        defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    private var records: SwiftDataRecordsRepository { SwiftDataRecordsRepository(modelContainer: store) }
    private var safetyCopies: FileSafetyCopyStore { FileSafetyCopyStore(directory: safetyCopyDirectory) }
    private var safetyCopyDirectory: URL { directory.appending(path: "SafetyCopy") }

    private func removeFiles() {
        try? FileManager.default.removeItem(at: directory)
    }

    private func makeContainer(storeFailed: Bool = false) -> AppContainer {
        AppContainer(
            store: store, defaults: defaults, storeFailed: storeFailed, safetyCopyDirectory: safetyCopyDirectory,
            now: { Self.now }
        )
    }

    /// A ViewModel whose previews and restores read through the given repositories.
    /// Each has its own queue, so a test can hold one while the other runs.
    private func makeViewModel(
        previewRecords: any RecordsRepository,
        restoreRecords: any RecordsRepository,
        changes: StoreChangeSignal = StoreChangeSignal(center: NotificationCenter()),
        readFile: @escaping @MainActor (URL) async throws -> Foundation.Data = { try await BackupFileReader().contents(of: $0) }
    ) -> RestoreViewModel {
        let dismissals = UserDefaultsTransferDismissalRepository(defaults: defaults)
        let settings = UserDefaultsSettingsRepository(defaults: defaults)
        return RestoreViewModel(
            previewRestore: PreviewRestore(
                records: previewRecords, dismissals: dismissals, coder: JSONBackupCoder(), safetyCopies: safetyCopies,
                settings: settings, queue: SerialQueue(), appVersion: "1.0", now: { Self.now }
            ),
            restoreBackup: RestoreBackup(
                records: restoreRecords, dismissals: dismissals, coder: JSONBackupCoder(), safetyCopies: safetyCopies,
                settings: settings, queue: SerialQueue(), appVersion: "1.0", now: { Self.now }
            ),
            settingsStore: makeContainer().makeSettingsStore(),
            changes: changes,
            readFile: readFile,
            storeFailed: false
        )
    }

    /// Writes `contents` to a new file, as if the owner picked it.
    private func makeFile(_ contents: Foundation.Data) throws -> URL {
        let url = directory.appending(path: "\(UUID().uuidString).json")
        try contents.write(to: url)
        return url
    }

    private func makeGoodFile() throws -> URL {
        try makeFile(JSONBackupCoder().encode(Self.fileBackup))
    }

    private func makeBadFile(_ kind: BadFile) throws -> URL {
        switch kind {
        case .damaged:
            try makeFile(Data(#"{"app": "Outflo", "formatVersion": 1, "wal"#.utf8))
        case .newerVersion:
            try makeFile(Data(#"{"app": "Outflo", "formatVersion": 2}"#.utf8))
        case .missing:
            directory.appending(path: "missing.json")
        }
    }

    /// Puts one wallet on the phone.
    @discardableResult
    private func addPhoneWallet() async throws -> Wallet {
        try await makeContainer().addWallet(preset: WalletPresets.bca, name: "", balance: 250_000)
    }

    // MARK: - Opening

    @Test func goodFileShowsThePreview() async throws {
        defer { removeFiles() }
        let wallet = try await addPhoneWallet()
        let container = makeContainer()
        let viewModel = container.makeRestoreViewModel(settingsStore: container.makeSettingsStore())

        await viewModel.openFile(.success(try makeGoodFile()))

        let preview = try #require(viewModel.preview)
        #expect(preview.backup == Self.fileBackup)
        #expect(preview.current.records == OutfloRecords(wallets: [wallet]))
        #expect(viewModel.origin == .file)
        #expect(viewModel.failure == nil)
        #expect(!viewModel.isWorking)
        #expect(!viewModel.needsAnotherLook)
        #expect(!viewModel.hasRestored)
        #expect(try await records.all() == OutfloRecords(wallets: [wallet]))
    }

    @Test(arguments: BadFile.allCases)
    func badFileShowsWhy(kind: BadFile) async throws {
        defer { removeFiles() }
        let wallet = try await addPhoneWallet()
        let container = makeContainer()
        let viewModel = container.makeRestoreViewModel(settingsStore: container.makeSettingsStore())

        await viewModel.openFile(.success(try makeBadFile(kind)))

        let expected: RestoreViewModel.Failure = switch kind {
        case .damaged: .unreadable
        case .newerVersion: .newerVersion
        case .missing: .cannotOpen
        }
        #expect(viewModel.failure == expected)
        #expect(viewModel.preview == nil)
        #expect(!viewModel.isWorking)
        #expect(try await records.all() == OutfloRecords(wallets: [wallet]))

        await viewModel.openFile(.success(try makeGoodFile()))

        #expect(viewModel.preview?.backup == Self.fileBackup)
        #expect(viewModel.failure == nil)
    }

    @Test func failedPickCannotOpen() async {
        defer { removeFiles() }
        let container = makeContainer()
        let viewModel = container.makeRestoreViewModel(settingsStore: container.makeSettingsStore())

        await viewModel.openFile(.failure(CocoaError(.fileReadNoPermission)))

        #expect(viewModel.failure == .cannotOpen)
        #expect(viewModel.preview == nil)
    }

    @Test func safetyCopyShowsThePreview() async throws {
        defer { removeFiles() }
        let container = makeContainer()
        let viewModel = container.makeRestoreViewModel(settingsStore: container.makeSettingsStore())

        await viewModel.openSafetyCopy()

        #expect(viewModel.failure == .cannotOpen)
        #expect(viewModel.preview == nil)

        try safetyCopies.stage(JSONBackupCoder().encode(Self.fileBackup))
        try safetyCopies.promoteStaged()
        await viewModel.openSafetyCopy()

        #expect(viewModel.preview?.backup == Self.fileBackup)
        #expect(viewModel.origin == .safetyCopy)
        #expect(viewModel.failure == nil)
    }

    @Test func unreadableStoreCannotOpen() async throws {
        defer { removeFiles() }
        let previewRecords = ControlledRecordsRepository(base: records)
        await previewRecords.failReads()
        let viewModel = makeViewModel(previewRecords: previewRecords, restoreRecords: records)

        await viewModel.openFile(.success(try makeGoodFile()))

        #expect(viewModel.failure == .cannotOpen)
        #expect(viewModel.preview == nil)
        #expect(!viewModel.isWorking)
    }

    /// Opening settles an interrupted restore first, which marks the setup steps done behind the settings store's back.
    @Test(arguments: Source.allCases)
    func openingReloadsTheSettings(source: Source) async throws {
        defer { removeFiles() }
        try await addPhoneWallet()
        // As a crash right after saving leaves it: the old data staged, other data in the store.
        try safetyCopies.stage(JSONBackupCoder().encode(Self.fileBackup))
        let container = makeContainer()
        let settingsStore = container.makeSettingsStore()
        let viewModel = container.makeRestoreViewModel(settingsStore: settingsStore)
        #expect(!settingsStore.settings.hasCompletedWalletSetup)
        #expect(!settingsStore.settings.hasCompletedCategorySetup)

        switch source {
        case .goodFile:
            await viewModel.openFile(.success(try makeGoodFile()))
        case .damagedFile:
            await viewModel.openFile(.success(try makeBadFile(.damaged)))
        case .safetyCopy:
            await viewModel.openSafetyCopy()
        }

        #expect((viewModel.preview == nil) == (source == .damagedFile))
        #expect(settingsStore.settings.hasCompletedWalletSetup)
        #expect(settingsStore.settings.hasCompletedCategorySetup)
    }

    @Test func unavailableOnTheFallbackStore() async throws {
        defer { removeFiles() }
        let container = makeContainer(storeFailed: true)
        let viewModel = container.makeRestoreViewModel(settingsStore: container.makeSettingsStore())

        await viewModel.openFile(.success(try makeGoodFile()))
        await viewModel.openSafetyCopy()

        #expect(!viewModel.isAvailable)
        #expect(viewModel.preview == nil)
        #expect(viewModel.failure == nil)
    }

    /// The safety copy could be shown, so an ignored guard would replace the file being opened.
    @Test(.timeLimit(.minutes(1))) func nothingElseRunsWhileOpening() async throws {
        defer { removeFiles() }
        try safetyCopies.stage(JSONBackupCoder().encode(Self.fileBackup))
        try safetyCopies.promoteStaged()
        let reader = HeldFileReader()
        let viewModel = makeViewModel(previewRecords: records, restoreRecords: records, readFile: reader.contents)
        let file = try makeGoodFile()
        let firstPick = Task { await viewModel.openFile(.success(file)) }
        while reader.readURLs.isEmpty, !Task.isCancelled {
            await Task.yield()
        }

        viewModel.cancel()
        await viewModel.openFile(.success(try makeBadFile(.damaged)))
        await viewModel.openSafetyCopy()

        #expect(reader.readURLs == [file])
        #expect(viewModel.isWorking)
        #expect(viewModel.opening == .file)
        #expect(viewModel.preview == nil)
        #expect(viewModel.failure == nil)

        reader.release()
        await firstPick.value
        #expect(viewModel.preview?.backup == Self.fileBackup)
        #expect(viewModel.origin == .file)
        #expect(viewModel.opening == nil)
        #expect(!viewModel.isWorking)
    }

    /// The picker needs a moment to close; nothing else may start in it, and the picked file must not get lost.
    @Test(.timeLimit(.minutes(1))) func opensOnlyOnceThePickerHasClosed() async throws {
        defer { removeFiles() }
        try safetyCopies.stage(JSONBackupCoder().encode(Self.fileBackup))
        try safetyCopies.promoteStaged()
        let picker = ClosingPicker()
        let reader = HeldFileReader()
        reader.release()
        let viewModel = makeViewModel(previewRecords: records, restoreRecords: records, readFile: reader.contents)
        let file = try makeGoodFile()
        let pick = Task { await viewModel.openFile(.success(file), afterWaiting: picker.waitUntilClosed) }
        while !picker.isWaitedFor, !Task.isCancelled {
            await Task.yield()
        }

        #expect(viewModel.isWorking)
        #expect(viewModel.opening == .file)
        await viewModel.openSafetyCopy()
        #expect(viewModel.preview == nil)
        #expect(reader.readURLs.isEmpty)

        picker.close()
        await pick.value
        #expect(viewModel.preview?.backup == Self.fileBackup)
        #expect(viewModel.origin == .file)
        #expect(!viewModel.isWorking)
    }

    /// Another backup would change what the owner is about to agree to.
    @Test func shownPreviewIsNotReplaced() async throws {
        defer { removeFiles() }
        try safetyCopies.stage(JSONBackupCoder().encode(Self.fileBackup))
        try safetyCopies.promoteStaged()
        let viewModel = makeViewModel(previewRecords: records, restoreRecords: records)
        await viewModel.openFile(.success(try makeGoodFile()))
        let shown = try #require(viewModel.preview)

        await viewModel.openSafetyCopy()
        await viewModel.openFile(.success(try makeBadFile(.damaged)))

        #expect(viewModel.preview == shown)
        #expect(viewModel.origin == .file)
        #expect(viewModel.failure == nil)
    }

    // MARK: - Confirming

    @Test func confirmRestores() async throws {
        defer { removeFiles() }
        try await addPhoneWallet()
        let container = makeContainer()
        let settingsStore = container.makeSettingsStore()
        let viewModel = container.makeRestoreViewModel(settingsStore: settingsStore)
        await viewModel.openFile(.success(try makeGoodFile()))
        #expect(!settingsStore.settings.hasCompletedCategorySetup)

        await viewModel.confirmShown()

        #expect(viewModel.preview == nil)
        #expect(viewModel.hasRestored)
        #expect(viewModel.failure == nil)
        #expect(!viewModel.isWorking)
        #expect(settingsStore.settings.hasCompletedWalletSetup)
        #expect(settingsStore.settings.hasCompletedCategorySetup)
        #expect(try await records.all() == Self.fileBackup.records)

        viewModel.finish()

        #expect(!viewModel.hasRestored)
    }

    /// A "restored" message that was never dismissed must not show after a later summary is closed.
    @Test func openingAgainForgetsTheLastRestore() async throws {
        defer { removeFiles() }
        let viewModel = makeViewModel(previewRecords: records, restoreRecords: records)
        await viewModel.openFile(.success(try makeGoodFile()))
        await viewModel.confirmShown()
        #expect(viewModel.hasRestored)

        await viewModel.openFile(.success(try makeGoodFile()))
        viewModel.cancel()

        #expect(!viewModel.hasRestored)
    }

    /// A second restore would find the restored data and ask again, or keep it as the safety copy.
    @Test func secondConfirmDoesNothing() async throws {
        defer { removeFiles() }
        let wallet = try await addPhoneWallet()
        let restoreRecords = ControlledRecordsRepository(base: records)
        let viewModel = makeViewModel(previewRecords: records, restoreRecords: restoreRecords)
        await viewModel.openFile(.success(try makeGoodFile()))

        let shown = try #require(viewModel.preview)

        let firstTap = Task { await viewModel.confirm(shown) }
        let secondTap = Task { await viewModel.confirm(shown) }
        await firstTap.value
        await secondTap.value

        #expect(await restoreRecords.readCount == 1)
        #expect(await restoreRecords.replaceCount == 1)
        #expect(viewModel.hasRestored)
        #expect(viewModel.preview == nil)
        #expect(!viewModel.needsAnotherLook)
        let safetyCopy = try #require(try safetyCopies.current())
        #expect(try JSONBackupCoder().decode(safetyCopy).records == OutfloRecords(wallets: [wallet]))
    }

    @Test func changedDataAsksAgain() async throws {
        defer { removeFiles() }
        try await addPhoneWallet()
        let container = makeContainer()
        let viewModel = container.makeRestoreViewModel(settingsStore: container.makeSettingsStore())
        await viewModel.openFile(.success(try makeGoodFile()))
        #expect(viewModel.preview?.currentCounts?.wallets == 1)
        _ = try await container.addWallet(preset: nil, name: "Cash", balance: 40_000)
        let changed = try await records.all()

        await viewModel.confirmShown()

        #expect(viewModel.needsAnotherLook)
        #expect(viewModel.preview?.backup == Self.fileBackup)
        #expect(viewModel.preview?.currentCounts?.wallets == 2)
        #expect(!viewModel.hasRestored)
        #expect(!viewModel.isWorking)
        #expect(try await records.all() == changed)

        await viewModel.refreshPreview()
        #expect(viewModel.needsAnotherLook)

        await viewModel.confirmShown()

        #expect(viewModel.hasRestored)
        #expect(!viewModel.needsAnotherLook)
        #expect(try await records.all() == Self.fileBackup.records)
    }

    /// The numbers were refreshed an instant before the tap, so the owner agreed to the old ones.
    @Test func agreeingToOldNumbersAsksAgain() async throws {
        defer { removeFiles() }
        let viewModel = makeViewModel(previewRecords: records, restoreRecords: records)
        await viewModel.openFile(.success(try makeGoodFile()))
        let seen = try #require(viewModel.preview)
        let wallet = try await addPhoneWallet()
        await viewModel.refreshPreview()
        #expect(viewModel.preview?.currentCounts?.wallets == 1)

        await viewModel.confirm(seen)

        #expect(viewModel.needsAnotherLook)
        #expect(!viewModel.hasRestored)
        #expect(viewModel.preview?.currentCounts?.wallets == 1)
        #expect(try await records.all() == OutfloRecords(wallets: [wallet]))
    }

    @Test func newPreviewOrCancelEndsTheSecondLook() async throws {
        defer { removeFiles() }
        let container = makeContainer()
        let viewModel = container.makeRestoreViewModel(settingsStore: container.makeSettingsStore())
        let file = try makeGoodFile()
        await viewModel.openFile(.success(file))
        try await addPhoneWallet()
        await viewModel.confirmShown()
        #expect(viewModel.needsAnotherLook)

        viewModel.cancel()
        await viewModel.openFile(.success(file))

        #expect(!viewModel.needsAnotherLook)

        _ = try await container.addWallet(preset: nil, name: "Cash", balance: 40_000)
        await viewModel.confirmShown()
        #expect(viewModel.needsAnotherLook)

        viewModel.cancel()

        #expect(!viewModel.needsAnotherLook)
        #expect(viewModel.preview == nil)
    }

    @Test func failedRestoreKeepsData() async throws {
        defer { removeFiles() }
        let wallet = try await addPhoneWallet()
        let restoreRecords = ControlledRecordsRepository(base: records)
        await restoreRecords.failNextReplacement()
        let viewModel = makeViewModel(previewRecords: records, restoreRecords: restoreRecords)
        await viewModel.openFile(.success(try makeGoodFile()))

        await viewModel.confirmShown()

        #expect(viewModel.failure == .notRestored)
        #expect(!viewModel.hasRestored)
        #expect(!viewModel.isWorking)
        #expect(viewModel.preview?.backup == Self.fileBackup)
        #expect(try await records.all() == OutfloRecords(wallets: [wallet]))
        #expect(try safetyCopies.current() == nil)

        await viewModel.confirmShown()

        #expect(viewModel.failure == nil)
        #expect(viewModel.hasRestored)
    }

    @Test func cancelChangesNothing() async throws {
        defer { removeFiles() }
        let wallet = try await addPhoneWallet()
        let container = makeContainer()
        let viewModel = container.makeRestoreViewModel(settingsStore: container.makeSettingsStore())
        await viewModel.openFile(.success(try makeGoodFile()))
        let shown = try #require(viewModel.preview)

        viewModel.cancel()
        await viewModel.confirm(shown)

        #expect(viewModel.preview == nil)
        #expect(!viewModel.hasRestored)
        #expect(viewModel.failure == nil)
        #expect(try await records.all() == OutfloRecords(wallets: [wallet]))
    }

    // MARK: - Refreshing

    @Test func arrivingNotificationUpdatesTheNumbers() async throws {
        defer { removeFiles() }
        try await addPhoneWallet()
        let container = makeContainer()
        let viewModel = container.makeRestoreViewModel(settingsStore: container.makeSettingsStore())
        await viewModel.openFile(.success(try makeGoodFile()))
        #expect(viewModel.preview?.currentCounts?.transactions == 0)
        let missingBefore = try #require(viewModel.preview?.missingCount)
        let notification = IncomingNotification(
            title: "Financial Diary", body: "You spent IDR 7,500.00 at Groceries.", date: Self.now
        )
        _ = try await container.logNotification(notification)

        await viewModel.refreshPreview()

        let preview = try #require(viewModel.preview)
        #expect(preview.backup == Self.fileBackup)
        #expect(preview.currentCounts?.transactions == 1)
        #expect(preview.missingCount > missingBefore)
        #expect(!viewModel.needsAnotherLook)
    }

    /// Posts until the observer, which starts listening at some later moment, has refreshed.
    @Test(.timeLimit(.minutes(1))) func storeChangeRefreshes() async throws {
        defer { removeFiles() }
        let center = NotificationCenter()
        let viewModel = makeViewModel(
            previewRecords: records, restoreRecords: records, changes: StoreChangeSignal(center: center)
        )
        await viewModel.openFile(.success(try makeGoodFile()))
        #expect(viewModel.preview?.currentCounts == nil)
        try await addPhoneWallet()
        let observer = Task { await viewModel.observeStoreChanges() }
        defer { observer.cancel() }

        while viewModel.preview?.currentCounts == nil, !Task.isCancelled {
            center.post(name: ModelContext.didSave, object: nil)
            await Task.yield()
        }

        #expect(viewModel.preview?.currentCounts?.wallets == 1)
    }

    /// Nothing is posted: the save came after the preview was built and before anyone listened.
    @Test(.timeLimit(.minutes(1))) func observingStartsWithARefresh() async throws {
        defer { removeFiles() }
        let viewModel = makeViewModel(previewRecords: records, restoreRecords: records)
        await viewModel.openFile(.success(try makeGoodFile()))
        #expect(viewModel.preview?.currentCounts == nil)
        try await addPhoneWallet()
        let observer = Task { await viewModel.observeStoreChanges() }
        defer { observer.cancel() }

        while viewModel.preview?.currentCounts == nil, !Task.isCancelled {
            await Task.yield()
        }

        #expect(viewModel.preview?.currentCounts?.wallets == 1)
    }

    /// The first element says that saves are being listened for, so a single one right after it must arrive.
    @Test(.timeLimit(.minutes(1))) func saveAfterTheFirstElementArrives() async {
        defer { removeFiles() }
        let center = NotificationCenter()
        var changes = StoreChangeSignal(center: center).changes(yieldsAtStart: true).makeAsyncIterator()

        #expect(await changes.next() != nil)
        center.post(name: ModelContext.didSave, object: nil)
        #expect(await changes.next() != nil)
    }

    @Test func failedRefreshKeepsTheNumbers() async throws {
        defer { removeFiles() }
        let previewRecords = ControlledRecordsRepository(base: records)
        let viewModel = makeViewModel(previewRecords: previewRecords, restoreRecords: records)
        await viewModel.openFile(.success(try makeGoodFile()))
        let shown = try #require(viewModel.preview)
        await previewRecords.failReads()

        await viewModel.refreshPreview()

        #expect(viewModel.preview == shown)
        #expect(viewModel.failure == nil)
    }

    // MARK: - Overlaps

    @Test(.timeLimit(.minutes(1))) func lateRefreshAfterCancelIsDropped() async throws {
        defer { removeFiles() }
        let previewRecords = ControlledRecordsRepository(base: records)
        let viewModel = makeViewModel(previewRecords: previewRecords, restoreRecords: records)
        await viewModel.openFile(.success(try makeGoodFile()))
        await previewRecords.holdReads()
        let refresh = Task { await viewModel.refreshPreview() }
        await previewRecords.waitUntilHeld()

        viewModel.cancel()
        await previewRecords.release()
        await refresh.value

        #expect(viewModel.preview == nil)
    }

    @Test(.timeLimit(.minutes(1))) func lateRefreshDuringConfirmIsDropped() async throws {
        defer { removeFiles() }
        try await addPhoneWallet()
        let previewRecords = ControlledRecordsRepository(base: records)
        let restoreRecords = ControlledRecordsRepository(base: records)
        let viewModel = makeViewModel(previewRecords: previewRecords, restoreRecords: restoreRecords)
        await viewModel.openFile(.success(try makeGoodFile()))
        let shown = try #require(viewModel.preview)
        _ = try await makeContainer().addWallet(preset: nil, name: "Cash", balance: 40_000)
        await previewRecords.holdReads()
        await restoreRecords.holdReads()
        let refresh = Task { await viewModel.refreshPreview() }
        await previewRecords.waitUntilHeld()
        let confirm = Task { await viewModel.confirmShown() }
        await restoreRecords.waitUntilHeld()

        await previewRecords.release()
        await refresh.value

        #expect(viewModel.isWorking)
        #expect(viewModel.preview == shown)
        await restoreRecords.release()
        await confirm.value
        #expect(viewModel.needsAnotherLook)
        #expect(viewModel.preview?.currentCounts?.wallets == 2)
    }

    @Test(.timeLimit(.minutes(1))) func lateRefreshAfterConfirmIsDropped() async throws {
        defer { removeFiles() }
        let previewRecords = ControlledRecordsRepository(base: records)
        let viewModel = makeViewModel(previewRecords: previewRecords, restoreRecords: records)
        await viewModel.openFile(.success(try makeGoodFile()))
        await previewRecords.holdReads()
        let refresh = Task { await viewModel.refreshPreview() }
        await previewRecords.waitUntilHeld()

        await viewModel.confirmShown()
        #expect(viewModel.hasRestored)
        await previewRecords.release()
        await refresh.value

        #expect(viewModel.preview == nil)
    }

    /// The data has changed too, so a refresh that isn't ignored would show other numbers.
    @Test(.timeLimit(.minutes(1))) func nothingElseRunsWhileRestoring() async throws {
        defer { removeFiles() }
        let restoreRecords = ControlledRecordsRepository(base: records)
        let viewModel = makeViewModel(previewRecords: records, restoreRecords: restoreRecords)
        await viewModel.openFile(.success(try makeGoodFile()))
        let shown = try #require(viewModel.preview)
        try await addPhoneWallet()
        await restoreRecords.holdReads()
        let confirm = Task { await viewModel.confirmShown() }
        await restoreRecords.waitUntilHeld()

        viewModel.cancel()
        #expect(viewModel.preview == shown)
        await viewModel.refreshPreview()
        #expect(viewModel.preview == shown)
        await viewModel.openSafetyCopy()
        #expect(viewModel.failure == nil)
        #expect(viewModel.isWorking)

        await restoreRecords.release()
        await confirm.value
        #expect(viewModel.needsAnotherLook)
        #expect(!viewModel.isWorking)
    }

    /// The restore fails without comparing, so only the skipped refresh can bring the new numbers.
    @Test(.timeLimit(.minutes(1))) func refreshSkippedWhileRestoringRunsAfterwards() async throws {
        defer { removeFiles() }
        let restoreRecords = ControlledRecordsRepository(base: records)
        let viewModel = makeViewModel(previewRecords: records, restoreRecords: restoreRecords)
        await viewModel.openFile(.success(try makeGoodFile()))
        #expect(viewModel.preview?.currentCounts == nil)
        await restoreRecords.holdReads()
        await restoreRecords.failReads()
        let confirm = Task { await viewModel.confirmShown() }
        await restoreRecords.waitUntilHeld()

        try await addPhoneWallet()
        await viewModel.refreshPreview()
        #expect(viewModel.preview?.currentCounts == nil)
        await restoreRecords.release()
        await confirm.value

        #expect(viewModel.failure == .notRestored)
        #expect(viewModel.preview?.currentCounts?.wallets == 1)
        #expect(!viewModel.isWorking)
    }

    /// The restore drops the running refresh and then fails without comparing.
    @Test(.timeLimit(.minutes(1))) func refreshDroppedByAFailedRestoreRunsAgain() async throws {
        defer { removeFiles() }
        let previewRecords = ControlledRecordsRepository(base: records)
        let restoreRecords = ControlledRecordsRepository(base: records)
        await restoreRecords.failReads()
        let viewModel = makeViewModel(previewRecords: previewRecords, restoreRecords: restoreRecords)
        await viewModel.openFile(.success(try makeGoodFile()))
        try await addPhoneWallet()
        await previewRecords.holdReads()
        let refresh = Task { await viewModel.refreshPreview() }
        await previewRecords.waitUntilHeld()

        let confirm = Task { await viewModel.confirmShown() }
        while viewModel.failure == nil, !Task.isCancelled {
            await Task.yield()
        }
        await previewRecords.release()
        await refresh.value
        await confirm.value

        #expect(viewModel.failure == .notRestored)
        #expect(viewModel.preview?.currentCounts?.wallets == 1)
    }
}

// MARK: - Helpers

private extension RestoreViewModel {
    /// Agrees to the numbers shown now.
    func confirmShown() async {
        guard let preview else {
            Issue.record("There is no preview to agree to")
            return
        }
        await confirm(preview)
    }
}

// MARK: - Fakes

/// A file picker that is still closing until `close()` is called.
@MainActor
private final class ClosingPicker {
    private(set) var isWaitedFor = false
    private var isClosed = false

    func waitUntilClosed() async {
        isWaitedFor = true
        while !isClosed, !Task.isCancelled {
            await Task.yield()
        }
    }

    /// Ends the wait.
    func close() {
        isClosed = true
    }
}

/// Reads picked files, but only once `release()` is called.
@MainActor
private final class HeldFileReader {
    private(set) var readURLs: [URL] = []
    private var isReleased = false

    func contents(of url: URL) async throws -> Foundation.Data {
        readURLs.append(url)
        while !isReleased {
            try Task.checkCancellation()
            await Task.yield()
        }
        return try Data(contentsOf: url)
    }

    /// Lets the held read and all later ones finish.
    func release() {
        isReleased = true
    }
}

/// The real records, whose reads can be held or made to fail and whose replacement can fail.
private actor ControlledRecordsRepository: RecordsRepository {
    struct StoreFailure: Error {}

    private(set) var readCount = 0
    private(set) var replaceCount = 0
    private let base: SwiftDataRecordsRepository
    private var holdsReads = false
    private var failsReads = false
    private var failsNextReplacement = false
    private var held: [CheckedContinuation<Void, Never>] = []

    init(base: SwiftDataRecordsRepository) {
        self.base = base
    }

    func all() async throws -> OutfloRecords {
        readCount += 1
        if holdsReads {
            await withCheckedContinuation { held.append($0) }
        }
        guard !failsReads else { throw StoreFailure() }
        return try await base.all()
    }

    func replaceAll(with records: OutfloRecords) async throws {
        replaceCount += 1
        guard !failsNextReplacement else {
            failsNextReplacement = false
            throw StoreFailure()
        }
        try await base.replaceAll(with: records)
    }

    /// Makes every later read fail.
    func failReads() {
        failsReads = true
    }

    /// Makes only the next replacement fail.
    func failNextReplacement() {
        failsNextReplacement = true
    }

    /// Makes every later read wait for `release()`.
    func holdReads() {
        holdsReads = true
    }

    /// Returns once a read is waiting, or the calling task is cancelled, so a test's time limit can end it.
    func waitUntilHeld() async {
        while held.isEmpty, !Task.isCancelled {
            await Task.yield()
        }
    }

    /// Lets the held reads and all later ones finish.
    func release() {
        holdsReads = false
        held.forEach { $0.resume() }
        held = []
    }
}
