//
//  FixedAssetDraft.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// What the owner fills in for a fixed asset, before it is checked.
public struct FixedAssetDraft: Equatable, Sendable {
    public let name: String
    public let value: Decimal
    /// Any moment on the day the value was estimated.
    public let valueDate: Date
    /// Nil when left out.
    public let purchasePrice: Decimal?

    /// Creates a draft.
    public init(name: String, value: Decimal, valueDate: Date, purchasePrice: Decimal?) {
        self.name = name
        self.value = value
        self.valueDate = valueDate
        self.purchasePrice = purchasePrice
    }
}

extension FixedAssetDraft {
    /// Returns the draft with a trimmed name and its date at 12:00.
    /// - Parameters:
    ///   - now: the value date can't be on a later day.
    ///   - calendar: decides which day a moment is on.
    /// - Throws: `DomainError.missingName` for a blank name; `.invalidAmount` unless the value and a given purchase price
    ///   are above 0; `.invalidDate` for a value date after today.
    func validated(now: Date, calendar: Calendar) throws -> FixedAssetDraft {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            throw DomainError.missingName
        }
        guard value > 0, purchasePrice.map({ $0 > 0 }) ?? true else {
            throw DomainError.invalidAmount
        }
        guard CalendarDay.days(from: now, to: valueDate, calendar: calendar) <= 0 else {
            throw DomainError.invalidDate
        }
        return FixedAssetDraft(
            name: trimmedName,
            value: value,
            valueDate: CalendarDay.noon(on: valueDate, calendar: calendar),
            purchasePrice: purchasePrice
        )
    }
}
