//
//  RestoreBackup.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// How a restore ended.
public enum RestoreResult: Equatable, Sendable {
    /// The data was replaced.
    case restored
    /// The data changed after the preview was shown; nothing was replaced.
    case changed(RestorePreview)
}

/// Replaces all data with a backup the owner agreed to, keeping the old data as the safety copy.
public struct RestoreBackup: Sendable {
    private let records: any RecordsRepository
    private let dismissals: any TransferDismissalRepository
    private let coder: any BackupCoding
    private let safetyCopies: any SafetyCopyStore
    private let currentBackup: CurrentBackupReader
    private let settler: RestoreSettler
    private let queue: SerialQueue

    /// Creates the use case.
    /// - Parameter queue: the one intake uses, so a notification that arrives during a restore lands in the new data.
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
        self.records = records
        self.dismissals = dismissals
        self.coder = coder
        self.safetyCopies = safetyCopies
        currentBackup = CurrentBackupReader(records: records, dismissals: dismissals, appVersion: appVersion, now: now)
        settler = RestoreSettler(currentBackup: currentBackup, coder: coder, safetyCopies: safetyCopies, settings: settings)
        self.queue = queue
    }

    /// Restores the backup of `preview`, unless the data is no longer what the preview showed.
    /// - Throws: when the old data can't be kept or the new data can't be saved; nothing has changed then.
    public func callAsFunction(_ preview: RestorePreview) async throws -> RestoreResult {
        try await queue.run {
            // Staging would write over a copy that an earlier restore could not promote.
            try await settler()
            let current = try await currentBackup()
            guard current.hasSameData(as: preview.current) else {
                return .changed(RestorePreview(backup: preview.backup, current: current))
            }
            do {
                try stage(current)
                try await records.replaceAll(with: preview.backup.records)
            } catch {
                // The first error is the one that matters; a copy that stays is settled later.
                try? safetyCopies.discardStaged()
                throw error
            }
            dismissals.replaceAll(with: preview.backup.dismissedTransferPairs)
            settler.markSetupDone()
            // The data is restored even if this fails; the copy stays staged and is settled later.
            try? settler.keepStaged(current)
            return .restored
        }
    }

    /// Stages `backup` and checks that it reads back the same.
    private func stage(_ backup: Backup) throws {
        try safetyCopies.stage(coder.encode(backup))
        guard let staged = try safetyCopies.staged() else {
            throw BackupError.verificationFailed
        }
        try coder.verify(staged, holds: backup)
    }
}
