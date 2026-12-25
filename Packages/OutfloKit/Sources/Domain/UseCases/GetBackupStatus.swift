//
//  GetBackupStatus.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

/// Reads what the owner is told about their backups.
public struct GetBackupStatus: Sendable {
    private let history: any ExportHistoryRepository

    /// Creates the use case.
    public init(history: any ExportHistoryRepository) {
        self.history = history
    }

    /// The current backup status.
    public func callAsFunction() -> BackupStatus {
        BackupStatus(lastExportedAt: history.lastExportedAt())
    }
}
