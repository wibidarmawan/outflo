//
//  TestClock.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Foundation

/// A clock a test can move, for code that takes a `@Sendable () -> Date`.
final class TestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var current: Date

    /// Creates the clock at `start`.
    init(_ start: Date) {
        current = start
    }

    /// The time now.
    var now: Date {
        lock.withLock { current }
    }

    /// Moves the clock to `date`.
    func set(_ date: Date) {
        lock.withLock { current = date }
    }
}
