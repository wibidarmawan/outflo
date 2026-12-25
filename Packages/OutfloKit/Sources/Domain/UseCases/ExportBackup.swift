//
//  ExportBackup.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Writes all of the owner's data into the contents of a backup file.
public struct ExportBackup: Sendable {
    private let records: any RecordsRepository
    private let dismissals: any TransferDismissalRepository
    private let coder: any BackupCoding
    private let queue: SerialQueue
    private let appVersion: String
    private let now: @Sendable () -> Date

    /// Creates the use case.
    /// - Parameter queue: the one intake uses, so an export never sees a half-stored notification.
    public init(
        records: any RecordsRepository,
        dismissals: any TransferDismissalRepository,
        coder: any BackupCoding,
        queue: SerialQueue,
        appVersion: String,
        now: @escaping @Sendable () -> Date
    ) {
        self.records = records
        self.dismissals = dismissals
        self.coder = coder
        self.queue = queue
        self.appVersion = appVersion
        self.now = now
    }

    /// The contents of a file that holds everything, checked by reading it back.
    /// - Throws: `BackupError.verificationFailed` when it reads back differently.
    public func callAsFunction() async throws -> Data {
        try await queue.run {
            let backup = Backup(
                records: try await records.all(),
                dismissedTransferPairs: dismissals.dismissedPairs(),
                exportedAt: now(),
                appVersion: appVersion
            )
            let contents = try coder.encode(backup)
            guard try coder.decode(contents) == backup else {
                throw BackupError.verificationFailed
            }
            return contents
        }
    }
}
