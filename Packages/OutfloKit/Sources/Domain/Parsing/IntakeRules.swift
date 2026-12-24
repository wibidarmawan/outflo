//
//  IntakeRules.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Constants for notification intake (spec 7.1, 7.5).
public enum IntakeRules {
    /// The title myBCA uses for spending notifications.
    public static let transactionTitle = "Financial Diary"
    /// The notification app name that belongs to the BCA wallet.
    public static let bcaAppName = "myBCA"
    /// Same text within this many seconds is flagged as a possible duplicate.
    public static let duplicateWindow: TimeInterval = 60
    /// Two different texts about one payment arrive at most this many seconds apart.
    public static let paymentPairWindow: TimeInterval = 60
    /// Matches an amount marker: "IDR" or "Rp", an optional space, then a digit.
    public static let amountMarkerPattern = #"(?i)\b(IDR|Rp)\s?[0-9]"#
}
