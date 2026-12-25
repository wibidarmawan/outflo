//
//  UserDefaultsExportHistoryRepository.swift
//  Data
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation

/// Stores when data was last exported in UserDefaults.
public final class UserDefaultsExportHistoryRepository: ExportHistoryRepository, @unchecked Sendable {
    private enum Key {
        static let lastExportedAt = "outflo.backup.lastExportedAt"
    }

    private let defaults: UserDefaults

    /// Creates the repository.
    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    public func lastExportedAt() -> Date? {
        defaults.object(forKey: Key.lastExportedAt) as? Date
    }

    public func recordExport(at date: Date) {
        defaults.set(date, forKey: Key.lastExportedAt)
    }
}
