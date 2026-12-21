//
//  ApplyCategoryPresets.swift
//  Domain
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation

/// Creates the chosen preset categories and moves any legacy myBCA categories into them (spec 6.3, 6.6).
public struct ApplyCategoryPresets: Sendable {
    private let categories: any CategoryRepository
    private let transactions: any TransactionRepository

    /// Creates the use case.
    public init(categories: any CategoryRepository, transactions: any TransactionRepository) {
        self.categories = categories
        self.transactions = transactions
    }

    /// Applies `presets` (always including both Others) and migrates remaining myBCA categories.
    /// Idempotent so a rerun safely finishes an interrupted run.
    public func callAsFunction(_ presets: [CategoryPreset]) async throws {
        try await ensurePresets(presets)
        try await migrateBCACategories()
    }

    // MARK: - Steps

    private func ensurePresets(_ presets: [CategoryPreset]) async throws {
        let wanted = Set(presets).union([CategoryPresets.other(.expense), CategoryPresets.other(.income)])
        let ordered = CategoryPresets.all.filter { wanted.contains($0) }
        var stored = try await categories.all()

        for preset in ordered {
            if stored.contains(where: { $0.matches(preset) }) {
                continue
            }
            if let index = stored.firstIndex(where: { $0.origin != .preset && $0.kind == preset.kind && $0.isNamed(preset.name) }) {
                let existing = stored[index]
                let adopted = Category(
                    id: existing.id,
                    name: preset.name,
                    origin: .preset,
                    colorKey: existing.colorKey,
                    symbolName: existing.symbolName,
                    kind: existing.kind,
                    presetKey: preset.key
                )
                try await categories.save(adopted)
                stored[index] = adopted
            } else {
                let created = Category(
                    name: preset.name,
                    origin: .preset,
                    colorKey: preset.colorKey,
                    symbolName: preset.symbolName,
                    kind: preset.kind,
                    presetKey: preset.key
                )
                try await categories.save(created)
                stored.append(created)
            }
        }
    }

    private func migrateBCACategories() async throws {
        let stored = try await categories.all()
        let bcaCategories = stored.filter { $0.origin == .bca }
        guard !bcaCategories.isEmpty else { return }

        let allTransactions = try await transactions.all()

        for bcaCategory in bcaCategories {
            if let presetKey = CategoryPresets.presetKey(forBCALabel: bcaCategory.name),
               let target = stored.first(where: { $0.kind == .expense && $0.presetKey == presetKey })
            {
                let toMove = allTransactions
                    .filter { $0.categoryID == bcaCategory.id }
                    .map { transaction in
                        var updated = transaction
                        updated.categoryID = target.id
                        return updated
                    }
                if !toMove.isEmpty {
                    try await transactions.saveAll(toMove)
                }
                try await categories.delete(id: bcaCategory.id)
            } else {
                let promoted = Category(
                    id: bcaCategory.id,
                    name: bcaCategory.name,
                    origin: .user,
                    colorKey: bcaCategory.colorKey,
                    symbolName: bcaCategory.symbolName,
                    kind: bcaCategory.kind,
                    presetKey: bcaCategory.presetKey
                )
                try await categories.save(promoted)
            }
        }
    }
}
