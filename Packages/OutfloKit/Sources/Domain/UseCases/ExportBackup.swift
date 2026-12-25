//
//  ExportBackup.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Writes all of the owner's data into the contents of a backup file.
public struct ExportBackup: Sendable {
    private let currentBackup: CurrentBackupReader
    private let coder: any BackupCoding
    private let queue: SerialQueue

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
        currentBackup = CurrentBackupReader(records: records, dismissals: dismissals, appVersion: appVersion, now: now)
        self.coder = coder
        self.queue = queue
    }

    /// The contents of a file that holds everything, checked by reading it back.
    /// - Throws: `BackupError.verificationFailed` when it reads back differently.
    public func callAsFunction() async throws -> Data {
        try await queue.run {
            let backup = try await currentBackup()
            let contents = try coder.encode(backup)
            try coder.verify(contents, holds: backup)
            return contents
        }
    }
}
