//
//  CurrentBackupReader.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Reads the data on the phone as a backup, for use inside a queue operation (it never enters the queue).
struct CurrentBackupReader: Sendable {
    let records: any RecordsRepository
    let dismissals: any TransferDismissalRepository
    let appVersion: String
    let now: @Sendable () -> Date

    /// Everything stored right now.
    func callAsFunction() async throws -> Backup {
        Backup(
            records: try await records.all(),
            dismissedTransferPairs: dismissals.dismissedPairs(),
            exportedAt: now(),
            appVersion: appVersion
        )
    }
}
