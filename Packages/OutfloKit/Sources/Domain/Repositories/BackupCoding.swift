//
//  BackupCoding.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Translates a backup to the contents of a file and back.
public protocol BackupCoding: Sendable {
    /// The contents of a file that holds `backup`.
    func encode(_ backup: Backup) throws -> Data
    /// The backup a file holds.
    /// - Throws: `BackupError.unreadable` or `.newerVersion`.
    func decode(_ contents: Data) throws -> Backup
}

extension BackupCoding {
    /// Reads `contents` back and compares them with the `backup` they were made from.
    /// - Throws: `BackupError.verificationFailed` when they differ.
    func verify(_ contents: Data, holds backup: Backup) throws {
        guard try decode(contents) == backup else {
            throw BackupError.verificationFailed
        }
    }
}
