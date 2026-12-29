//
//  RecordExport.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Remembers that data was exported just now.
public struct RecordExport: Sendable {
    private let history: any ExportHistoryRepository
    private let now: @Sendable () -> Date

    /// Creates the use case.
    public init(history: any ExportHistoryRepository, now: @escaping @Sendable () -> Date) {
        self.history = history
        self.now = now
    }

    /// Records an export at the current time.
    public func callAsFunction() {
        history.recordExport(at: now())
    }
}
