//
//  Fakes.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation
@testable import Domain

/// In-memory transaction store.
actor FakeTransactionRepository: TransactionRepository {
    private var stored: [Transaction]

    init(_ transactions: [Transaction] = []) {
        stored = transactions
    }

    func all() -> [Transaction] { stored }

    func transactions(from: Date, to: Date) -> [Transaction] {
        stored.filter { $0.date >= from && $0.date < to }
    }

    func transaction(id: UUID) -> Transaction? {
        stored.first { $0.id == id }
    }

    func save(_ transaction: Transaction) {
        if let index = stored.firstIndex(where: { $0.id == transaction.id }) {
            stored[index] = transaction
        } else {
            stored.append(transaction)
        }
    }

    func delete(id: UUID) {
        stored.removeAll { $0.id == id }
    }
}

/// In-memory category store.
actor FakeCategoryRepository: CategoryRepository {
    private var stored: [Domain.Category]

    init(_ categories: [Domain.Category] = []) {
        stored = categories
    }

    func all() -> [Domain.Category] { stored }

    func category(named name: String) -> Domain.Category? {
        stored.first { $0.name == name }
    }

    func save(_ category: Domain.Category) {
        if let index = stored.firstIndex(where: { $0.id == category.id }) {
            stored[index] = category
        } else {
            stored.append(category)
        }
    }
}

/// In-memory intake status.
actor FakeIntakeStatusRepository: IntakeStatusRepository {
    private var current = IntakeStatus()

    func status() -> IntakeStatus { current }

    func recordReceived(at date: Date, ignored: Bool) {
        current.lastReceivedAt = date
        if ignored {
            current.ignoredCount += 1
        }
    }
}

/// In-memory settings; tests use it from one task at a time.
final class FakeSettingsRepository: SettingsRepository, @unchecked Sendable {
    private var stored: AppSettings

    init(_ settings: AppSettings = .defaults) {
        stored = settings
    }

    func load() -> AppSettings { stored }

    func save(_ settings: AppSettings) {
        stored = settings
    }
}

/// Parser that returns scripted outcomes keyed by body.
struct FakeParser: NotificationParsing {
    var outcomes: [String: NotificationParseOutcome] = [:]
    var bodiesWithAmount: Set<String> = []

    func parse(body: String) -> NotificationParseOutcome {
        outcomes[body] ?? .unrecognized
    }

    func containsAmount(_ text: String) -> Bool {
        bodiesWithAmount.contains(text)
    }
}
