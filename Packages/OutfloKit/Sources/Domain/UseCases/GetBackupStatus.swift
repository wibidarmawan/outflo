//
//  GetBackupStatus.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

/// Reads what the owner is told about their backups.
public struct GetBackupStatus: Sendable {
    private let history: any ExportHistoryRepository
    private let safetyCopies: any SafetyCopyStore

    /// Creates the use case.
    public init(history: any ExportHistoryRepository, safetyCopies: any SafetyCopyStore) {
        self.history = history
        self.safetyCopies = safetyCopies
    }

    /// The current backup status.
    public func callAsFunction() -> BackupStatus {
        BackupStatus(lastExportedAt: history.lastExportedAt(), safetyCopySavedAt: safetyCopies.savedAt())
    }
}
