//
//  PreviewRestore.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Where the backup to preview comes from.
public enum RestoreSource: Sendable {
    /// The contents of a picked file.
    case file(Data)
    /// The data from before the last restore.
    case safetyCopy
    /// A backup already read, compared again with the data as it is now.
    case checked(Backup)
}

/// Shows what restoring a backup would replace; settling an interrupted restore is the only thing it may change.
public struct PreviewRestore: Sendable {
    private let builder: RestorePreviewBuilder
    private let settler: RestoreSettler
    private let queue: SerialQueue

    /// Creates the use case.
    /// - Parameter queue: the one intake uses, so a preview never sees a half-stored notification.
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
        let currentBackup = CurrentBackupReader(records: records, dismissals: dismissals, appVersion: appVersion, now: now)
        builder = RestorePreviewBuilder(currentBackup: currentBackup, coder: coder, safetyCopies: safetyCopies)
        settler = RestoreSettler(currentBackup: currentBackup, coder: coder, safetyCopies: safetyCopies, settings: settings)
        self.queue = queue
    }

    /// The backup from `source` beside the data on the phone.
    /// - Throws: `BackupError`; `DomainError.notFound` when there is no safety copy; or the error of reading the copy or the data,
    ///   or of settling.
    public func callAsFunction(_ source: RestoreSource) async throws -> RestorePreview {
        try await queue.run {
            // Until a copy left staged is settled, the safety copy may not be the data from before the last restore.
            switch source {
            case .file, .safetyCopy:
                try await settler()
            case .checked:
                break
            }
            return try await builder(source)
        }
    }
}

/// Builds a preview for use inside a queue operation (it never enters the queue).
struct RestorePreviewBuilder: Sendable {
    let currentBackup: CurrentBackupReader
    let coder: any BackupCoding
    let safetyCopies: any SafetyCopyStore

    /// The preview of `source` against the data as it is now.
    func callAsFunction(_ source: RestoreSource) async throws -> RestorePreview {
        let backup = try backup(from: source)
        return RestorePreview(backup: backup, current: try await currentBackup())
    }

    private func backup(from source: RestoreSource) throws -> Backup {
        switch source {
        case .file(let contents):
            return try coder.decode(contents)
        case .safetyCopy:
            guard let contents = try safetyCopies.current() else { throw DomainError.notFound }
            return try coder.decode(contents)
        case .checked(let backup):
            return backup
        }
    }
}
