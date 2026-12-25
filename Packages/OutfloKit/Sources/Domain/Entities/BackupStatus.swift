//
//  BackupStatus.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// What the owner is told about their backups.
public struct BackupStatus: Equatable, Sendable {
    /// When data was last exported, or nil when it never was.
    public var lastExportedAt: Date?

    /// Creates a status.
    public init(lastExportedAt: Date? = nil) {
        self.lastExportedAt = lastExportedAt
    }
}
