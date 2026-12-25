//
//  AssetSheetFactory.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain

/// Builds the ViewModels of the sheets the Assets & Debts tab opens.
@MainActor
struct AssetSheetFactory {
    /// Edits a debt with its payments, or adds one for nil.
    let makeDebtForm: @MainActor (Debt?, [DebtPayment]) -> DebtFormViewModel
    /// Records a payment on a debt.
    let makeDebtPayment: @MainActor (Debt) -> DebtPaymentViewModel
    /// Edits money owed to the owner, or adds it for nil.
    let makeMoneyOwedForm: @MainActor (MoneyOwed?) -> MoneyOwedFormViewModel
    /// Records money that came back.
    let makeMoneyReceived: @MainActor (MoneyOwed) -> MoneyReceivedViewModel
    /// Edits a fixed asset, or adds one for nil.
    let makeFixedAssetForm: @MainActor (FixedAsset?) -> FixedAssetFormViewModel
}
