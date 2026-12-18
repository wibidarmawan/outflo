//
//  SpikeListView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import SwiftData
import SwiftUI
import UserNotifications

/// Throwaway list of spike records with a badge-permission button; deleted in Task 3.4.
struct SpikeListView: View {
    // MARK: - Properties

    @Query(sort: \SpikeRecord.receivedAt, order: .reverse) private var records: [SpikeRecord]
    @State private var badgeAuthorizationResult: String?

    // MARK: - Body

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button("Allow Badge", action: requestBadgeAuthorization)
                    if let badgeAuthorizationResult {
                        Text(verbatim: badgeAuthorizationResult)
                            .foregroundStyle(.secondary)
                    }
                }
                Section("Records (\(records.count))") {
                    ForEach(records) { record in
                        recordRow(record)
                    }
                }
            }
            .navigationTitle("Spike")
        }
    }

    // MARK: - Subviews

    private func recordRow(_ record: SpikeRecord) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: record.title)
                .font(.headline)
            Text(verbatim: record.body)
            if let notificationDate = record.notificationDate {
                Text("Notification: \(notificationDate.formatted(date: .abbreviated, time: .standard))")
                    .font(.caption)
            } else {
                Text("Notification: no date")
                    .font(.caption)
            }
            Text("Received: \(record.receivedAt.formatted(date: .abbreviated, time: .standard))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Actions

    private func requestBadgeAuthorization() {
        Task { @MainActor in
            do {
                let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.badge])
                badgeAuthorizationResult = granted ? "Badge allowed" : "Badge denied"
            } catch {
                badgeAuthorizationResult = "Badge request failed: \(error.localizedDescription)"
            }
        }
    }
}
