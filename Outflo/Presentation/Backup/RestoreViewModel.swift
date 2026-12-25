//
//  RestoreViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation
import Observation
import os

/// State for replacing all data with a picked file or the data from before the last restore.
@Observable
@MainActor
final class RestoreViewModel {
    /// Why nothing was restored; the data hasn't changed in any of these.
    enum Failure: Equatable {
        /// Not an Outflo file, or a damaged one.
        case unreadable
        /// A newer Outflo made the file.
        case newerVersion
        /// The file, the safety copy or the data on the phone couldn't be read.
        case cannotOpen
        /// The data couldn't be replaced.
        case notRestored
    }

    /// Where the previewed backup came from.
    enum Origin {
        case file, safetyCopy
    }

    // MARK: - State

    /// False when the data store failed to open: a restore would vanish with the process.
    let isAvailable: Bool
    /// Shows the screen that picks a file.
    var isShowingImporter = false
    /// Where `preview` came from.
    private(set) var origin = Origin.file
    /// What the owner is asked to agree to; nil while the sheet is closed.
    private(set) var preview: RestorePreview?
    /// Where the backup now being opened comes from; nil when none is.
    private(set) var opening: Origin?
    /// True while a file is being checked or the data replaced.
    private(set) var isWorking = false
    /// True when the data changed just before the owner agreed, so they must look at the new numbers.
    private(set) var needsAnotherLook = false
    /// True after a restore until `finish()` or the next open.
    private(set) var hasRestored = false
    /// Why the last attempt failed; nil when there is nothing to tell.
    var failure: Failure?

    /// Goes up whenever a refresh that is still running becomes outdated.
    @ObservationIgnored private var previewGeneration = 0
    /// True from a call to refresh until its numbers are shown, so one that was skipped or dropped runs later.
    @ObservationIgnored private var needsRefresh = false
    @ObservationIgnored private let previewRestore: PreviewRestore
    @ObservationIgnored private let restoreBackup: RestoreBackup
    @ObservationIgnored private let settingsStore: AppSettingsStore
    @ObservationIgnored private let changes: StoreChangeSignal
    @ObservationIgnored private let readFile: @MainActor (URL) async throws -> Data
    private static let logger = Logger(subsystem: "com.wibisono.Outflo", category: "RestoreViewModel")

    // MARK: - Init

    /// Creates the view model.
    /// - Parameter readFile: returns the contents of a picked file; injected for tests.
    init(
        previewRestore: PreviewRestore,
        restoreBackup: RestoreBackup,
        settingsStore: AppSettingsStore,
        changes: StoreChangeSignal,
        readFile: @escaping @MainActor (URL) async throws -> Data,
        storeFailed: Bool
    ) {
        self.previewRestore = previewRestore
        self.restoreBackup = restoreBackup
        self.settingsStore = settingsStore
        self.changes = changes
        self.readFile = readFile
        isAvailable = !storeFailed
    }

    // MARK: - Opening

    /// Checks the picked file and shows what restoring it would replace, or why it can't be used.
    /// - Parameter wait: returns once the file picker has closed; nothing else can start meanwhile.
    func openFile(_ result: Result<URL, any Error>, afterWaiting wait: @MainActor () async -> Void = {}) async {
        await open(.file) {
            await wait()
            return .file(try await readFile(result.get()))
        }
    }

    /// Shows what bringing back the data from before the last restore would replace.
    func openSafetyCopy() async {
        await open(.safetyCopy) { .safetyCopy }
    }

    private func open(_ newOrigin: Origin, source: () async throws -> RestoreSource) async {
        guard isAvailable, !isWorking, preview == nil else {
            return
        }
        beginWork()
        hasRestored = false
        opening = newOrigin
        // The new preview reads the data after this.
        needsRefresh = false
        do {
            preview = try await previewRestore(source())
            origin = newOrigin
            needsAnotherLook = false
        } catch {
            Self.logger.error("Opening a backup failed: \(error.localizedDescription, privacy: .public)")
            failure = switch error {
            case BackupError.unreadable: .unreadable
            case BackupError.newerVersion: .newerVersion
            default: .cannotOpen
            }
        }
        opening = nil
        await endWork()
    }

    // MARK: - Refreshing

    /// Compares the previewed backup with the data as it is now; a failure keeps the numbers, since `confirm` compares again.
    /// While a file is checked or the data replaced, it waits for that to end.
    func refreshPreview() async {
        needsRefresh = true
        guard !isWorking, let shown = preview else {
            return
        }
        previewGeneration += 1
        let generation = previewGeneration
        do {
            let refreshed = try await previewRestore(.checked(shown.backup))
            guard generation == previewGeneration else {
                return
            }
            preview = refreshed
            needsRefresh = false
        } catch {
            Self.logger.error("Refreshing a preview failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Refreshes the preview at once and after every store save, until the calling task is cancelled.
    func observeStoreChanges() async {
        for await _ in changes.changes(yieldsAtStart: true) {
            await refreshPreview()
        }
    }

    // MARK: - Confirming

    /// Replaces all data with the previewed backup, or shows new numbers when the data changed in the meantime.
    /// - Parameter agreed: the preview the owner was looking at, which may be older than `preview`.
    func confirm(_ agreed: RestorePreview) async {
        guard !isWorking, preview != nil else {
            return
        }
        beginWork()
        needsAnotherLook = false
        do {
            switch try await restoreBackup(agreed) {
            case .restored:
                preview = nil
                hasRestored = true
            case .changed(let current):
                preview = current
                needsAnotherLook = true
            }
        } catch {
            Self.logger.error("Restore failed: \(error.localizedDescription, privacy: .public)")
            failure = .notRestored
        }
        await endWork()
    }

    /// Closes the preview without changing anything.
    func cancel() {
        guard !isWorking else {
            return
        }
        previewGeneration += 1
        preview = nil
        needsAnotherLook = false
    }

    /// Ends the "restored" message, ready for the next restore.
    func finish() {
        hasRestored = false
    }

    // MARK: - Helpers

    private func beginWork() {
        isWorking = true
        failure = nil
        previewGeneration += 1
    }

    /// Reloads the settings too: opening and restoring can mark the setup steps done, which a later save would undo.
    /// Then runs the refresh that the work skipped or dropped.
    private func endWork() async {
        settingsStore.reload()
        isWorking = false
        if needsRefresh {
            await refreshPreview()
        }
    }
}
