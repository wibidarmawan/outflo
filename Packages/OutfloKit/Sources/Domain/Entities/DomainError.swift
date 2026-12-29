//
//  DomainError.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Rule violations reported by use cases.
public enum DomainError: Error, Equatable, Sendable {
    case missingAmount
    case invalidAmount
    /// A day in the future where only today or earlier makes sense.
    case invalidDate
    case missingName
    case duplicateCategoryName
    case notFound
    /// myBCA categories come back with the next notification, so only the owner's own can be deleted.
    case cannotDeleteBCACategory
    /// Each kind's Other category is required as the fallback and cannot be deleted.
    case cannotDeleteOtherCategory
    case duplicateWalletName
    case walletInUse
    case sameWallet
    case missingWallet
    case categoryKindMismatch
    case cannotChangeAdjustment
    /// Another wallet already claims one of the source app names.
    case sourceAppInUse
    /// A repayment larger than what that person still owes.
    case exceedsMoneyOwed
    /// Changing or deleting the transaction would leave less than nothing owed.
    case moneyOwedBelowZero
}
