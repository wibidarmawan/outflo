//
//  BackupError.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

/// Why a backup file could not be written or read.
public enum BackupError: Error, Equatable, Sendable {
    /// Not an Outflo file, damaged, or two records of one kind share an id.
    case unreadable
    /// A newer Outflo made the file.
    case newerVersion
    /// The written file did not read back as the same data.
    case verificationFailed
}
