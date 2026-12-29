//
//  JSONBackupCoder.swift
//  Data
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation

/// Writes a backup as versioned JSON and reads every version written so far.
public struct JSONBackupCoder: BackupCoding {
    /// What every file says first, in any version.
    private struct Header: Decodable {
        let app: String
        let formatVersion: Int
    }

    /// Creates the coder.
    public init() {}

    public func encode(_ backup: Backup) throws -> Foundation.Data {
        // Dates keep the default strategy, seconds since the reference date: ISO 8601 would drop their fractions.
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(BackupFileV1(backup))
    }

    public func decode(_ contents: Foundation.Data) throws -> Backup {
        let decoder = JSONDecoder()
        do {
            let header = try decoder.decode(Header.self, from: contents)
            guard header.app == BackupFileV1.appName else { throw BackupError.unreadable }
            guard header.formatVersion <= BackupFileV1.version else { throw BackupError.newerVersion }
            guard header.formatVersion >= BackupFileV1.oldestVersion else { throw BackupError.unreadable }
            return try decoder.decode(BackupFileV1.self, from: contents).backup()
        } catch is DecodingError {
            throw BackupError.unreadable
        }
    }
}
