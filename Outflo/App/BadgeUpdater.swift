//
//  BadgeUpdater.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import UserNotifications

/// Sets the app icon badge to the number of transactions waiting for review (spec 7.7).
struct BadgeUpdater {
    /// Updates the badge. A denied permission is fine: the Summary tab badge still shows the count.
    func refresh(pendingCount: Int) async {
        try? await UNUserNotificationCenter.current().setBadgeCount(pendingCount)
    }
}

extension BadgeUpdater {
    /// Asks for badge permission; the system shows its own prompt once.
    func requestAuthorization() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.badge])
    }
}
