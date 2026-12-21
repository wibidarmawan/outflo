//
//  CategoryPresetSelection.swift
//  Outflo
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Domain

/// Tracks which category presets are selected in onboarding or What's New, keeping both Others locked on.
struct CategoryPresetSelection: Equatable {
    private var selected: Set<CategoryPreset>

    /// Creates a selection seeded with `selected` (defaulting to `CategoryPresets.defaultSelection`) plus both Others.
    init(selected: [CategoryPreset] = CategoryPresets.defaultSelection) {
        self.selected = Set(selected).union(Self.requiredPresets)
    }

    /// Whether `preset` is currently selected.
    func contains(_ preset: CategoryPreset) -> Bool {
        selected.contains(preset)
    }

    /// Toggles `preset`, ignoring Other presets which stay always selected.
    mutating func toggle(_ preset: CategoryPreset) {
        guard preset.key != CategoryPresets.otherKey else { return }
        if selected.contains(preset) {
            selected.remove(preset)
        } else {
            selected.insert(preset)
        }
    }

    /// The selected presets in `CategoryPresets.all` order, always including both Others.
    var presets: [CategoryPreset] {
        CategoryPresets.all.filter { selected.contains($0) || $0.key == CategoryPresets.otherKey }
    }

    private static var requiredPresets: [CategoryPreset] {
        [CategoryPresets.other(.expense), CategoryPresets.other(.income)]
    }
}
