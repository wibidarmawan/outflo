//
//  UserDefaultsIntakeStatusRepository.swift
//  Data
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation

/// Stores when notifications last arrived in UserDefaults; never stores notification text.
public final class UserDefaultsIntakeStatusRepository: IntakeStatusRepository, @unchecked Sendable {
    private enum Key {
        static let lastReceivedAt = "outflo.intake.lastReceivedAt"
        static let ignoredCount = "outflo.intake.ignoredCount"
    }

    private let defaults: UserDefaults
    /// Serializes the read-modify-write in `recordReceived`.
    private let lock = NSLock()

    /// Creates the repository.
    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    public func status() async throws -> IntakeStatus {
        lock.withLock {
            IntakeStatus(
                lastReceivedAt: defaults.object(forKey: Key.lastReceivedAt) as? Date,
                ignoredCount: defaults.integer(forKey: Key.ignoredCount)
            )
        }
    }

    public func recordReceived(at date: Date, ignored: Bool) async throws {
        lock.withLock {
            defaults.set(date, forKey: Key.lastReceivedAt)
            if ignored {
                defaults.set(defaults.integer(forKey: Key.ignoredCount) + 1, forKey: Key.ignoredCount)
            }
        }
    }
}
