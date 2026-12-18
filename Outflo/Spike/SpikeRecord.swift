//
//  SpikeRecord.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation
import SwiftData

/// Throwaway record of one notification passed in by the spike intent; deleted in Task 3.4.
@Model
final class SpikeRecord {
    /// The notification title as Shortcuts passed it.
    var title: String
    /// The notification body as Shortcuts passed it.
    var body: String
    /// The notification date, if Shortcuts could pass one.
    var notificationDate: Date?
    /// When the intent stored the record.
    var receivedAt: Date

    /// Creates a record from the values the intent received.
    init(title: String, body: String, notificationDate: Date?, receivedAt: Date) {
        self.title = title
        self.body = body
        self.notificationDate = notificationDate
        self.receivedAt = receivedAt
    }
}
