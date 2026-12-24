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

/// Keeps the Summary tab badge, the app icon badge and the rows that open Review in step with the Review queue.
@Observable
@MainActor
final class RootViewModel {
    /// What waits in the Review queue.
    private(set) var reviewCounts = ReviewCounts()

    @ObservationIgnored private let getReviewCounts: GetReviewCounts
    @ObservationIgnored private let storeChanges: StoreChangeSignal
    @ObservationIgnored private let badgeUpdater: BadgeUpdater
    private static let logger = Logger(subsystem: "com.wibisono.Outflo", category: "RootViewModel")

    /// Creates the view model.
    init(getReviewCounts: GetReviewCounts, storeChanges: StoreChangeSignal, badgeUpdater: BadgeUpdater) {
        self.getReviewCounts = getReviewCounts
        self.storeChanges = storeChanges
        self.badgeUpdater = badgeUpdater
    }

    /// Reloads the counts and updates the icon badge.
    func refresh() async {
        do {
            reviewCounts = try await getReviewCounts()
            await badgeUpdater.refresh(pendingCount: reviewCounts.waiting)
        } catch {
            Self.logger.error("Review counts failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Refreshes after every store save until the calling task is cancelled.
    func observeStoreChanges() async {
        for await _ in storeChanges.changes() {
            await refresh()
        }
    }
}
