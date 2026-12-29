//
//  SerialQueue.swift
//  Domain
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Foundation

/// Runs async operations one at a time, in the order they were submitted.
public actor SerialQueue {
    /// How many operations have been submitted, so a test can tell that one is waiting its turn.
    private(set) var submittedCount = 0
    /// Finishes when the last submitted operation finishes.
    private var tail: Task<Void, Never>?

    /// Creates an empty queue.
    public init() {}

    /// Runs `operation` once every operation submitted before it has finished, even if this caller is cancelled.
    /// `operation` must not run on this queue again: it would wait for itself forever.
    /// - Returns: what `operation` returns.
    public func run<Result: Sendable>(_ operation: @escaping @Sendable () async throws -> Result) async throws -> Result {
        submittedCount += 1
        let previous = tail
        let current = Task {
            await previous?.value
            return try await operation()
        }
        tail = Task { _ = try? await current.value }
        return try await current.value
    }
}
