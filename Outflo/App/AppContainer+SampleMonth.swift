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

/// Debug-only sample data: the month used in the Summary mockups plus wallets, income, transfers, debts, money owed and
/// fixed assets, for the Simulator.
extension AppContainer {
    // MARK: - Types

    /// `daysUntilDue` counts from today, and `remaining` is what is left after `monthsPaid` installments.
    private typealias SampleDebt = (
        name: String, remaining: Decimal, daysUntilDue: Int, installment: Decimal?, repeatsMonthly: Bool, monthsPaid: Int
    )
    /// `daysUntilDue` counts from today; nil for no return date.
    private typealias SampleMoneyOwed = (name: String, remaining: Decimal, daysUntilDue: Int?)
    /// `valueAge` is how many days ago the value was estimated.
    private typealias SampleFixedAsset = (name: String, value: Decimal, valueAge: Int, purchasePrice: Decimal?)

    // MARK: - Constants

    /// Launch argument that turns seeding on.
    private static let seedArgument = "-seedSampleMonth"
    /// Launch argument that seeds long lists of debts, money owed and fixed assets instead of the short ones, with or without the month.
    private static let seedManyAssetsArgument = "-seedManyAssets"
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
    /// Incoming money in myBCA's text format, as (amount, sender).
    private static let sampleIncome: [(amount: String, sender: String)] = [
        ("11,000,000.00", "PT MAJU BERSAMA"),
        ("250,000.00", "RINA ANGGRAINI"),
    ]
    /// A Financial Diary text the BCA reader doesn't recognize, so Review has something to fix.
    private static let sampleUnrecognizedBody = "You paid IDR 75,000.00 to Tokopedia."
    /// Last month's notifications, so the month stepper has a full month behind it.
    private static let previousMonthBodies = [
        "You received IDR 11,000,000.00 from PT MAJU BERSAMA.",
        "You spent IDR 450,000.00 at Groceries.",
        "You spent IDR 185,000.00 at Food & Beverage.",
        "You spent IDR 120,000.00 at Transportation.",
        "You spent IDR 310,000.00 at Utilities.",
        "You spent IDR 275,000.00 at Business Expense.",
    ]
    /// Day of last month the first previous-month sample lands on; the rest follow every `previousMonthDayStep` days.
    private static let previousMonthFirstDay = 2
    private static let previousMonthDayStep = 4
    private static let gopayPresetKey = "gopay"
    private static let cashPresetKey = "cash"
    /// Opening balances of the sample wallets, keyed by preset.
    private static let sampleWallets: [(presetKey: String, balance: Decimal)] = [
        (WalletPresets.bca.key, 8_500_000),
        (gopayPresetKey, 250_000),
        (cashPresetKey, 300_000),
    ]
    /// Today's movements, dated now so they show up in the wallet balances.
    private static let sampleTopUpAmount: Decimal = 200_000
    private static let sampleCashLunchAmount: Decimal = 35_000
    private static let sampleCashLunchCategory = "Food & Beverage"
    /// One overdue, one without an installment and one with it and a payment history.
    private static let sampleDebts: [SampleDebt] = [
        ("Kartu Toko", 300_000, -4, nil, false, 0),
        ("SPayLater", 700_000, 12, nil, true, 0),
        ("Pinjaman Bank", 4_500_000, 27, 500_000, true, 4),
    ]
    /// Enough for the compact list: two overdue, long names and a large amount.
    private static let manySampleDebts: [SampleDebt] = [
        ("Kartu Toko", 300_000, -5, nil, false, 0),
        ("Pinjaman Koperasi Karyawan", 1_200_000, -2, 400_000, true, 0),
        ("Kartu Kredit", 2_350_000, 3, nil, true, 0),
        ("SPayLater", 700_000, 11, nil, true, 0),
        ("GoPay Later", 185_000, 13, nil, true, 0),
        ("Cicilan Motor Honda Vario 160", 14_400_000, 21, 1_200_000, true, 0),
        ("Pinjaman Bank", 4_500_000, 26, 500_000, true, 4),
        ("KPR Rumah", 412_000_000, 31, 3_850_000, true, 0),
    ]
    /// Paid off right after it is added.
    private static let samplePaidOffDebt = (name: "Cicilan Laptop", amount: Decimal(750_000), daysUntilDue: -39)
    /// One overdue, one with a date and one without.
    private static let sampleMoneyOwed: [SampleMoneyOwed] = [
        ("Andi", 150_000, -3),
        ("Budi", 500_000, 16),
        ("Sari", 300_000, nil),
    ]
    /// Enough for the compact list: one overdue and several without a date.
    private static let manySampleMoneyOwed: [SampleMoneyOwed] = [
        ("Andi", 150_000, -3),
        ("Budi", 500_000, 16),
        ("Citra", 75_000, 18),
        ("Patungan vila teman kantor", 1_350_000, 36),
        ("Dewi", 250_000, nil),
        ("Eko", 100_000, nil),
        ("Sari", 300_000, nil),
    ]
    /// Received in full right after it is added.
    private static let sampleSettledMoneyOwed = (name: "Rina", amount: Decimal(200_000), daysUntilDue: -25)
    /// One with a purchase price and one without.
    private static let sampleFixedAssets: [SampleFixedAsset] = [
        ("Motor", 15_000_000, 24, 19_500_000),
        ("Laptop", 9_000_000, 5, nil),
    ]
    /// Enough for the compact list, with values from three to hundreds of millions.
    private static let manySampleFixedAssets: [SampleFixedAsset] = [
        ("Rumah", 850_000_000, 178, 620_000_000),
        ("Mobil", 165_000_000, 53, 240_000_000),
        ("Motor", 15_000_000, 24, 19_500_000),
        ("Laptop", 9_000_000, 5, nil),
        ("Kamera", 7_500_000, 75, nil),
        ("Sepeda", 3_200_000, 130, nil),
    ]
    private static let seedLogger = Logger(subsystem: "com.wibisono.Outflo", category: "SampleMonth")

    // MARK: - Seeding

    /// Records the sample data when launched with `-seedSampleMonth`: the debts, the money owed and the fixed assets while
    /// there are none, and the rest while the current month is still empty. `-seedManyAssets` swaps in the long lists.
    func seedSampleMonthIfRequested() async {
        let arguments = ProcessInfo.processInfo.arguments
        let seedsMonth = arguments.contains(Self.seedArgument)
        let seedsManyAssets = arguments.contains(Self.seedManyAssetsArgument)
        guard seedsMonth || seedsManyAssets else {
            return
        }
        do {
            try await seedSampleDebts(seedsManyAssets ? Self.manySampleDebts : Self.sampleDebts)
            try await seedSampleMoneyOwed(seedsManyAssets ? Self.manySampleMoneyOwed : Self.sampleMoneyOwed)
            try await seedSampleFixedAssets(seedsManyAssets ? Self.manySampleFixedAssets : Self.sampleFixedAssets)
            guard seedsMonth, try await getTransactions(monthContaining: now()).isEmpty else {
                return
            }
            let wallets = try await seedSampleWallets()
            try await logAndConfirm(previousMonthNotifications(), keepPending: 0)
            try await logAndConfirm(sampleNotifications(), keepPending: Self.samplePendingCount)
            try await seedTodayMovements(wallets: wallets)
        } catch {
            Self.seedLogger.error("Seeding failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: - Steps

    /// Adds BCA, GoPay and Cash when there are no wallets yet, so notifications land in BCA.
    private func seedSampleWallets() async throws -> [Wallet] {
        let existing = try await getWallets()
        guard existing.isEmpty else {
            return existing
        }
        var added: [Wallet] = []
        for sample in Self.sampleWallets {
            guard let preset = WalletPresets.preset(key: sample.presetKey) else {
                continue
            }
            added.append(try await addWallet(preset: preset, name: "", balance: sample.balance))
        }
        return added
    }

    /// Adds the sample debts when there are none yet.
    private func seedSampleDebts(_ samples: [SampleDebt]) async throws {
        guard try await getDebts().isEmpty else {
            return
        }
        for sample in samples {
            let installment = sample.installment ?? 0
            let dueDate = sampleDay(daysFromToday: sample.daysUntilDue)
            var debt = try await addDebt(DebtDraft(
                name: sample.name,
                remainingAmount: sample.remaining + installment * Decimal(sample.monthsPaid),
                dueDate: calendar.date(byAdding: .month, value: -sample.monthsPaid, to: dueDate) ?? dueDate,
                repeatsMonthly: sample.repeatsMonthly,
                monthlyInstallment: sample.installment
            ))
            for _ in 0..<sample.monthsPaid {
                debt = try await recordDebtPayment(id: debt.id, amount: installment, paidAt: debt.dueDate)
            }
        }
        let paidOff = try await addDebt(DebtDraft(
            name: Self.samplePaidOffDebt.name,
            remainingAmount: Self.samplePaidOffDebt.amount,
            dueDate: sampleDay(daysFromToday: Self.samplePaidOffDebt.daysUntilDue),
            repeatsMonthly: true,
            monthlyInstallment: nil
        ))
        try await recordDebtPayment(id: paidOff.id, amount: Self.samplePaidOffDebt.amount)
    }

    /// Adds the sample money owed when there is none yet.
    private func seedSampleMoneyOwed(_ samples: [SampleMoneyOwed]) async throws {
        guard try await getMoneyOwed().isEmpty else {
            return
        }
        for sample in samples {
            try await addMoneyOwed(MoneyOwedDraft(
                name: sample.name,
                remainingAmount: sample.remaining,
                dueDate: sample.daysUntilDue.map { sampleDay(daysFromToday: $0) }
            ))
        }
        let settled = try await addMoneyOwed(MoneyOwedDraft(
            name: Self.sampleSettledMoneyOwed.name,
            remainingAmount: Self.sampleSettledMoneyOwed.amount,
            dueDate: sampleDay(daysFromToday: Self.sampleSettledMoneyOwed.daysUntilDue)
        ))
        try await recordMoneyReceived(id: settled.id, amount: Self.sampleSettledMoneyOwed.amount)
    }

    /// Adds the sample fixed assets when there are none yet.
    private func seedSampleFixedAssets(_ samples: [SampleFixedAsset]) async throws {
        guard try await getFixedAssets().isEmpty else {
            return
        }
        for sample in samples {
            try await addFixedAsset(FixedAssetDraft(
                name: sample.name,
                value: sample.value,
                valueDate: sampleDay(daysFromToday: -sample.valueAge),
                purchasePrice: sample.purchasePrice
            ))
        }
    }

    /// Logs each notification through the real intake path, then confirms all but the newest `keepPending`.
    private func logAndConfirm(_ notifications: [IncomingNotification], keepPending: Int) async throws {
        var stored: [Domain.Transaction] = []
        for notification in notifications {
            if case .stored(let transaction) = try await logTransactionFromNotification(notification) {
                stored.append(transaction)
            }
        }
        for transaction in stored.dropLast(keepPending) where transaction.canBeConfirmed {
            try await confirmTransaction(id: transaction.id)
        }
    }

    /// A GoPay top-up from BCA and a cash lunch, both dated now.
    private func seedTodayMovements(wallets: [Wallet]) async throws {
        let bca = wallets.first { $0.sourceAppNames.contains(IntakeRules.bcaAppName) }
        let gopay = wallets.first { $0.presetKey == Self.gopayPresetKey }
        let cash = wallets.first { $0.presetKey == Self.cashPresetKey }
        if let bca, let gopay {
            _ = try await addTransfer(fromWalletID: bca.id, toWalletID: gopay.id, amount: Self.sampleTopUpAmount, note: nil, date: now())
        }
        let allCategories = try await getCategories()
        let food = allCategories.first { $0.kind == .expense && $0.presetKey == "food" }
            ?? allCategories.first { $0.kind == .expense && $0.name == Self.sampleCashLunchCategory }
        if let cash, let food {
            _ = try await addManualTransaction(
                kind: .expense,
                amount: Self.sampleCashLunchAmount,
                categoryID: food.id,
                walletID: cash.id,
                note: nil,
                date: now()
            )
        }
    }

    // MARK: - Helpers

    private func sampleDay(daysFromToday days: Int) -> Date {
        calendar.date(byAdding: .day, value: days, to: now()) ?? now()
    }

    /// This month's spending, then income, then one unrecognized text, so the newest pending rows include it.
    private func sampleNotifications() -> [IncomingNotification] {
        let spending = Self.sampleAmounts.flatMap { sample in
            sample.amounts.map { "You spent IDR \($0) at \(sample.category)." }
        }
        let income = Self.sampleIncome.map { "You received IDR \($0.amount) from \($0.sender)." }
        let bodies = income + spending + [Self.sampleUnrecognizedBody]
        return bodies.enumerated().map { index, body in
            IncomingNotification(title: IntakeRules.transactionTitle, body: body, date: sampleDate(index: index))
        }
    }

    private func previousMonthNotifications() -> [IncomingNotification] {
        guard let lastMonth = calendar.date(byAdding: .month, value: -1, to: now()) else {
            return []
        }
        var components = calendar.dateComponents([.year, .month], from: lastMonth)
        return Self.previousMonthBodies.enumerated().compactMap { index, body in
            components.day = Self.previousMonthFirstDay + index * Self.previousMonthDayStep
            components.hour = Self.firstSampleHour + index
            guard let date = calendar.date(from: components) else {
                return nil
            }
            return IncomingNotification(title: IntakeRules.transactionTitle, body: body, date: date)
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
