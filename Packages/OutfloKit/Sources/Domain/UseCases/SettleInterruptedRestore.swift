//
//  SettleInterruptedRestore.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Finishes or forgets a restore that the app did not live to complete; does nothing when there is none.
public struct SettleInterruptedRestore: Sendable {
    private let settler: RestoreSettler
    private let queue: SerialQueue

    /// Creates the use case.
    /// - Parameter queue: the one intake and restore use, so a running restore is never taken for an interrupted one.
    public init(
        records: any RecordsRepository,
        dismissals: any TransferDismissalRepository,
        coder: any BackupCoding,
        safetyCopies: any SafetyCopyStore,
        settings: any SettingsRepository,
        queue: SerialQueue,
        appVersion: String,
        now: @escaping @Sendable () -> Date
    ) {
        settler = RestoreSettler(
            currentBackup: CurrentBackupReader(records: records, dismissals: dismissals, appVersion: appVersion, now: now),
            coder: coder,
            safetyCopies: safetyCopies,
            settings: settings
        )
        self.queue = queue
    }

    /// Keeps the staged copy as the safety copy when the data was replaced, and discards it when it wasn't.
    /// - Throws: when a copy or the data can't be read, a newer Outflo staged the copy, or it can't be moved; the staged copy then waits for the next try.
    public func callAsFunction() async throws {
        try await queue.run {
            try await settler()
        }
    }
}

/// The last steps of a restore, for use inside a queue operation (it never enters the queue).
struct RestoreSettler: Sendable {
    let currentBackup: CurrentBackupReader
    let coder: any BackupCoding
    let safetyCopies: any SafetyCopyStore
    let settings: any SettingsRepository

    /// Settles what an earlier restore left staged, if anything.
    /// Limit: an edit saved while a copy is still staged also makes the data differ, so it looks replaced.
    func callAsFunction() async throws {
        guard let contents = try safetyCopies.staged() else { return }
        let staged: Backup
        do {
            staged = try coder.decode(contents)
        } catch BackupError.unreadable {
            // It can't be brought back, and keeping it would block every later restore.
            try safetyCopies.discardStaged()
            return
        }
        guard try await !currentBackup().hasSameData(as: staged) else {
            try safetyCopies.discardStaged()
            return
        }
        markSetupDone()
        try keepStaged(staged)
    }

    /// Marks the wallet and category steps done, so nothing adds default categories to restored data.
    func markSetupDone() {
        var updated = settings.load()
        updated.hasCompletedWalletSetup = true
        updated.hasCompletedCategorySetup = true
        settings.save(updated)
    }

    /// Makes the staged copy, which holds `staged`, the safety copy; one of an empty phone is discarded instead.
    func keepStaged(_ staged: Backup) throws {
        guard !staged.records.isEmpty else {
            try safetyCopies.discardStaged()
            return
        }
        try safetyCopies.promoteStaged()
    }
}
