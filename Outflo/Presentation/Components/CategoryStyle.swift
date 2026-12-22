//
//  CategoryStyle.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// Maps a category color key to its Asset Catalog color (DESIGN.md "Category palette").
/// Every palette color keeps the dark `GlyphInk` glyph at 3:1 or more, so glyphs are always dark.
enum CategoryStyle {
    /// The chip color for `key`; gray when the category is missing.
    static func color(_ key: CategoryColorKey?) -> Color {
        guard let key else {
            return .gray
        }
        switch key {
        case .purple: return Color(.categoryPurple)
        case .green: return Color(.categoryGreen)
        case .orange: return Color(.categoryOrange)
        case .blue: return Color(.categoryBlue)
        case .yellow: return Color(.categoryYellow)
        case .pink: return Color(.categoryRed)
        case .teal: return Color(.categoryTeal)
        case .indigo: return Color(.categoryIndigo)
        }
    }
}
