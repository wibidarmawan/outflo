//
//  SerialQueue.swift
//  Domain
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Foundation

/// Runs async operations one at a time, in the order they were submitted.
actor SerialQueue {
    /// Finishes when the last submitted operation finishes.
    private var tail: Task<Void, Never>?

    /// Runs `operation` once every operation submitted before it has finished, even if this caller is cancelled.
    /// - Returns: what `operation` returns.
    func run<Result: Sendable>(_ operation: @escaping @Sendable () async throws -> Result) async throws -> Result {
        let previous = tail
        let current = Task {
            await previous?.value
            return try await operation()
        }
        tail = Task { _ = try? await current.value }
        return try await current.value
    }
}
