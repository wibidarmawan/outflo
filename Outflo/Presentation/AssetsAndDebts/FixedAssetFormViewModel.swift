//
//  FixedAssetFormViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation
import Observation

/// State for the sheet that adds or edits a fixed asset.
@Observable
@MainActor
final class FixedAssetFormViewModel: Identifiable {
    // MARK: - Constants

    private static let oneSecond: TimeInterval = 1

    // MARK: - State

    /// The asset being edited; nil for a new one.
    let asset: FixedAsset?
    /// The end of today: a value can't be from the future.
    let latestValueDate: Date
    var name: String
    /// What it is worth now, as typed.
    var valueText: String
    /// What it cost, as typed; empty means the owner leaves it out.
    var purchasePriceText: String
    /// True from the first tap on Save or Delete; it stays true after a success, while the sheet closes.
    private(set) var isSaving = false

    /// The date the owner picked in this form; nil while the date follows the value.
    private var pickedValueDate: Date?
    /// When the form opened, which is the date of a new value.
    @ObservationIgnored private let today: Date
    /// The value the field opened with, which has at most two decimals; nil for a new asset.
    @ObservationIgnored private let openedValue: Decimal?
    /// What the form held when it opened, to notice changes.
    @ObservationIgnored private var initialDraft: FixedAssetDraft?
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let language: AppLanguage
    @ObservationIgnored private let addFixedAsset: AddFixedAsset
    @ObservationIgnored private let updateFixedAsset: UpdateFixedAsset
    @ObservationIgnored private let deleteFixedAsset: DeleteFixedAsset

    // MARK: - Init

    /// Creates the view model.
    /// - Parameters:
    ///   - asset: the asset to edit; nil adds one.
    ///   - language: decides the amounts' separators.
    ///   - calendar: the same calendar the use cases use.
    init(
        asset: FixedAsset?,
        language: AppLanguage,
        addFixedAsset: AddFixedAsset,
        updateFixedAsset: UpdateFixedAsset,
        deleteFixedAsset: DeleteFixedAsset,
        calendar: Calendar,
        now: () -> Date
    ) {
        self.asset = asset
        self.language = language
        self.addFixedAsset = addFixedAsset
        self.updateFixedAsset = updateFixedAsset
        self.deleteFixedAsset = deleteFixedAsset
        self.calendar = calendar
        let openedAt = now()
        today = openedAt
        // Not the moment itself: a value of today is stored at 12:00, which the picker would reject in the morning.
        latestValueDate = calendar.dateInterval(of: .day, for: openedAt)?.end.addingTimeInterval(-Self.oneSecond) ?? openedAt
        name = asset?.name ?? ""
        let openedValueText = asset.map { AmountInput.text(for: $0.value, language: language) } ?? ""
        valueText = openedValueText
        openedValue = AmountInput.parse(openedValueText, language: language)
        purchasePriceText = asset?.purchasePrice.map { AmountInput.text(for: $0, language: language) } ?? ""
        initialDraft = draft
    }

    // MARK: - Value date

    /// Any moment on the day the value is from: the day the owner picked in this form, or else today for a new value, or
    /// else the stored day. A new name or purchase price therefore never makes an old value look fresh.
    var valueDate: Date {
        get {
            if let pickedValueDate {
                return pickedValueDate
            }
            guard let asset, typedValue == openedValue else {
                return today
            }
            return asset.valueDate
        }
        set {
            pickedValueDate = newValue
        }
    }

    // MARK: - Derived

    /// True when every field is valid and, for an existing asset, something changed.
    var canSave: Bool {
        guard !isSaving, let draft else {
            return false
        }
        return asset == nil || draft != initialDraft
    }

    /// The fields as a draft; nil while one of them is not valid.
    private var draft: FixedAssetDraft? {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, let typedValue, typedValue > 0 else {
            return nil
        }
        let typedPurchasePrice = purchasePriceText.trimmingCharacters(in: .whitespacesAndNewlines)
        var purchasePrice: Decimal?
        if !typedPurchasePrice.isEmpty {
            // A misplaced separator blocks saving instead of dropping the purchase price.
            guard let parsed = AmountInput.parse(typedPurchasePrice, language: language), parsed > 0 else {
                return nil
            }
            purchasePrice = parsed
        }
        return FixedAssetDraft(
            name: trimmedName,
            value: typedValue,
            valueDate: draftValueDate,
            purchasePrice: purchasePrice
        )
    }

    private var typedValue: Decimal? {
        AmountInput.parse(valueText, language: language)
    }

    /// The value's date; the stored one while the day is the same, so another time of day is no change.
    private var draftValueDate: Date {
        guard let asset, calendar.isDate(valueDate, inSameDayAs: asset.valueDate) else {
            return valueDate
        }
        return asset.valueDate
    }

    // MARK: - Actions

    /// Stores the asset.
    /// - Returns: false when it is already being saved, so a second tap does nothing.
    /// - Throws: `DomainError.invalidAmount` when a field is not valid; `.invalidDate` for a day in the future;
    ///   `.notFound` when the asset is gone.
    @discardableResult
    func save() async throws -> Bool {
        guard !isSaving else {
            return false
        }
        guard canSave, let draft else {
            throw DomainError.invalidAmount
        }
        isSaving = true
        do {
            if let asset {
                try await updateFixedAsset(id: asset.id, draft: draft)
            } else {
                try await addFixedAsset(draft)
            }
        } catch {
            isSaving = false
            throw error
        }
        return true
    }

    /// Deletes the asset being edited.
    func delete() async throws {
        guard let asset, !isSaving else {
            return
        }
        isSaving = true
        do {
            try await deleteFixedAsset(id: asset.id)
        } catch {
            isSaving = false
            throw error
        }
    }
}
