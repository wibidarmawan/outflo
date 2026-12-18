//
//  LogTransactionIntent.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import AppIntents
import Domain
import Foundation

/// The "Log Transaction" Shortcuts action: stores a myBCA notification and refreshes the badge.
struct LogTransactionIntent: AppIntent {
    static let title: LocalizedStringResource = "Log Transaction"
    static let description = IntentDescription("Stores a myBCA notification in Outflo.")
    static let openAppWhenRun = false

    /// The notification title, from the Notification trigger.
    @Parameter(title: "Title")
    var title: String

    /// The notification body, from the Notification trigger.
    @Parameter(title: "Body")
    var body: String

    /// The notification date; when Shortcuts passes none, the time the action runs is used.
    @Parameter(title: "Date")
    var date: Date?

    @MainActor
    func perform() async throws -> some IntentResult {
        let container = AppContainer.shared
        let notification = IncomingNotification(title: title, body: body, date: date ?? container.now())
        _ = try await container.logTransactionFromNotification(notification)
        await BadgeUpdater().refresh(pendingCount: try await container.getPendingCount())
        return .result()
    }
}
