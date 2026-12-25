//
//  ExportHistoryRepository.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Stores when data was last exported.
public protocol ExportHistoryRepository: Sendable {
    /// When data was last exported, or nil when it never was.
    func lastExportedAt() -> Date?
    /// Records an export made at `date`.
    func recordExport(at date: Date)
}
