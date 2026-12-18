//
//  IntakeStatus.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// When the automation last delivered a notification, and how many were ignored.
public struct IntakeStatus: Equatable, Sendable {
    public var lastReceivedAt: Date?
    /// Notifications dropped because they held no amount (their text is never stored).
    public var ignoredCount: Int

    /// Creates an intake status.
    public init(lastReceivedAt: Date? = nil, ignoredCount: Int = 0) {
        self.lastReceivedAt = lastReceivedAt
        self.ignoredCount = ignoredCount
    }
}
