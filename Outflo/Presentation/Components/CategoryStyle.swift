//
//  CategoryStyle.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// Maps a category color key to its dynamic system color (DESIGN.md "Category palette").
enum CategoryStyle {
    /// Glyph color on light chips (yellow, mint, cyan), where white would lack contrast.
    private static let darkGlyph = Color.black.opacity(0.85)
    private static let lightChipKeys: Set<CategoryColorKey> = [.yellow, .mint, .cyan]

    /// The chip color for `key`; gray when the category is missing.
    static func color(_ key: CategoryColorKey?) -> Color {
        guard let key else {
            return .gray
        }
        switch key {
        case .purple: return .purple
        case .green: return .green
        case .orange: return .orange
        case .blue: return .blue
        case .yellow: return .yellow
        case .pink: return .pink
        case .teal: return .teal
        case .indigo: return .indigo
        case .mint: return .mint
        case .cyan: return .cyan
        case .brown: return .brown
        }
    }

    /// The glyph color drawn on a chip of `key`.
    static func glyphColor(_ key: CategoryColorKey?) -> Color {
        guard let key, lightChipKeys.contains(key) else {
            return .white
        }
        return darkGlyph
    }
}
