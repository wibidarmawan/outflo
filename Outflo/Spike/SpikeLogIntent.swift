//
//  SpikeLogIntent.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import AppIntents
import Foundation
import SwiftData
import UserNotifications

/// Throwaway intent that stores a notification and sets the badge to the record count; deleted in Task 3.4.
struct SpikeLogIntent: AppIntent {
    static let title: LocalizedStringResource = "Log Transaction (Spike)"
    static let openAppWhenRun = false

    /// The notification title.
    @Parameter(title: "Title")
    var title: String

    /// The notification body.
    @Parameter(title: "Body")
    var body: String

    /// The notification date, when Shortcuts can provide it.
    @Parameter(title: "Date")
    var date: Date?

    func perform() async throws -> some IntentResult {
        let container = try ModelContainer(for: SpikeRecord.self)
        let context = ModelContext(container)
        context.insert(SpikeRecord(title: title, body: body, notificationDate: date, receivedAt: .now))
        try context.save()
        let totalRecords = try context.fetchCount(FetchDescriptor<SpikeRecord>())
        try await UNUserNotificationCenter.current().setBadgeCount(totalRecords)
        return .result()
    }
}
