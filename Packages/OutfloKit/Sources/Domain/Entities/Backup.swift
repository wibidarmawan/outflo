//
//  Backup.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// All of the owner's data at one moment, as export saves it and restore brings it back.
public struct Backup: Equatable, Sendable {
    /// Every record at that moment.
    public let records: OutfloRecords
    /// The transfer matches the owner dismissed.
    public let dismissedTransferPairs: Set<TransferPair>
    /// When it was made.
    public let exportedAt: Date
    /// The version of the app that made it.
    public let appVersion: String

    /// Creates a backup.
    public init(records: OutfloRecords, dismissedTransferPairs: Set<TransferPair>, exportedAt: Date, appVersion: String) {
        self.records = records
        self.dismissedTransferPairs = dismissedTransferPairs
        self.exportedAt = exportedAt
        self.appVersion = appVersion
    }

    /// Compares records and pairs, not when or by which version it was made.
    public func hasSameData(as other: Backup) -> Bool {
        records == other.records && dismissedTransferPairs == other.dismissedTransferPairs
    }
}
