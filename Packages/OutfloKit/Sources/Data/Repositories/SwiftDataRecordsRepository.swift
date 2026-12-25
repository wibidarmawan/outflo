//
//  SwiftDataRecordsRepository.swift
//  Data
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation
import SwiftData

/// Reads every SwiftData table on its own serial model context.
@ModelActor
public actor SwiftDataRecordsRepository: RecordsRepository {
    public func all() throws -> OutfloRecords {
        try OutfloRecords(
            transactions: modelContext.fetch(FetchDescriptor<TransactionModel>()).map(\.entity),
            categories: modelContext.fetch(FetchDescriptor<CategoryModel>()).map(\.entity),
            categoryRules: modelContext.fetch(FetchDescriptor<CategoryRuleModel>()).map(\.entity),
            wallets: modelContext.fetch(FetchDescriptor<WalletModel>()).map(\.entity),
            debts: modelContext.fetch(FetchDescriptor<DebtModel>()).map(\.entity),
            debtPayments: modelContext.fetch(FetchDescriptor<DebtPaymentModel>()).map(\.entity),
            moneyOwed: modelContext.fetch(FetchDescriptor<MoneyOwedModel>()).map(\.entity),
            fixedAssets: modelContext.fetch(FetchDescriptor<FixedAssetModel>()).map(\.entity)
        )
    }
}
