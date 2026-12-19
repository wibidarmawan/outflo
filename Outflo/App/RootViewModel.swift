//
//  RootViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation
import Observation
import os

/// Keeps the Review tab badge and the app icon badge in step with the pending count.
@Observable
@MainActor
final class RootViewModel {
    /// Transactions waiting in the Review queue.
    private(set) var pendingCount = 0

    @ObservationIgnored private let getPendingCount: GetPendingCount
    @ObservationIgnored private let storeChanges: StoreChangeSignal
    @ObservationIgnored private let badgeUpdater: BadgeUpdater
    private static let logger = Logger(subsystem: "com.wibisono.Outflo", category: "RootViewModel")

    /// Creates the view model.
    init(getPendingCount: GetPendingCount, storeChanges: StoreChangeSignal, badgeUpdater: BadgeUpdater) {
        self.getPendingCount = getPendingCount
        self.storeChanges = storeChanges
        self.badgeUpdater = badgeUpdater
    }

    /// Reloads the pending count and updates the icon badge.
    func refresh() async {
        do {
            pendingCount = try await getPendingCount()
            await badgeUpdater.refresh(pendingCount: pendingCount)
        } catch {
            Self.logger.error("Pending count failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Refreshes after every store save until the calling task is cancelled.
    func observeStoreChanges() async {
        for await _ in storeChanges.changes() {
            await refresh()
        }
    }
}
