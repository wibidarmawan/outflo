//
//  AppContainer+SampleMonth.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

#if DEBUG
import Domain
import Foundation
import os

/// Debug-only sample data: the month used in the Summary mockups, for screenshots on the Simulator.
extension AppContainer {
    // MARK: - Constants

    /// Launch argument that turns seeding on.
    private static let seedArgument = "-seedSampleMonth"
    /// The mockup month runs from day 1 to day 18.
    private static let sampleLastDay = 18
    /// The newest samples stay pending so the "to review" row shows, as in the mockups.
    private static let samplePendingCount = 3
    /// Spreads samples over the month: sample `i` lands on day `(i * daySpread) % lastDay + 1`.
    private static let daySpread = 7
    private static let firstSampleHour = 8
    private static let sampleHourSpan = 13
    /// Gap between samples pulled back to before now, so each keeps a distinct time.
    private static let sampleSpacing: TimeInterval = 60
    /// Amounts in myBCA's own text format, per category; they total Rp2,199,200.
    private static let sampleAmounts: [(category: String, amounts: [String])] = [
        ("Business Expense", ["150,000.00", "98,400.00", "320,000.00", "244,000.00"]),
        ("Groceries", ["85,500.00", "120,000.00", "64,800.00", "156,000.00", "60,000.00"]),
        ("Food & Beverage", ["31,000.00", "45,000.00", "52,500.00", "28,000.00", "67,500.00", "38,000.00", "54,000.00", "36,000.00"]),
        ("Transportation", ["50,000.00", "22,500.00", "35,000.00", "50,000.00", "41,000.00", "60,000.00", "40,000.00"]),
        ("Utilities", ["150,000.00", "25,000.00", "75,000.00"]),
    ]
    private static let seedLogger = Logger(subsystem: "com.wibisono.Outflo", category: "SampleMonth")

    // MARK: - Seeding

    /// Records the sample month through the real notification path when launched with `-seedSampleMonth`
    /// and the current month is still empty.
    func seedSampleMonthIfRequested() async {
        guard ProcessInfo.processInfo.arguments.contains(Self.seedArgument) else {
            return
        }
        do {
            guard try await getTransactions(monthContaining: now()).isEmpty else {
                return
            }
            var storedIDs: [UUID] = []
            for notification in sampleNotifications() {
                if case .stored(let transaction) = try await logTransactionFromNotification(notification) {
                    storedIDs.append(transaction.id)
                }
            }
            for id in storedIDs.dropLast(Self.samplePendingCount) {
                try await confirmTransaction(id: id)
            }
        } catch {
            Self.seedLogger.error("Seeding failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: - Helpers

    private func sampleNotifications() -> [IncomingNotification] {
        let bodies = Self.sampleAmounts.flatMap { sample in
            sample.amounts.map { "You spent IDR \($0) at \(sample.category)." }
        }
        return bodies.enumerated().map { index, body in
            IncomingNotification(title: IntakeRules.transactionTitle, body: body, date: sampleDate(index: index))
        }
    }

    /// A date in the current month, on or before today, unique per sample so none is dropped as a duplicate.
    private func sampleDate(index: Int) -> Date {
        let today = now()
        let lastDay = min(Self.sampleLastDay, calendar.component(.day, from: today))
        var components = calendar.dateComponents([.year, .month], from: today)
        components.day = (index * Self.daySpread) % lastDay + 1
        components.hour = Self.firstSampleHour + index % Self.sampleHourSpan
        components.minute = index
        let date = calendar.date(from: components) ?? today
        return min(date, today.addingTimeInterval(-Double(index) * Self.sampleSpacing))
    }
}
#endif
