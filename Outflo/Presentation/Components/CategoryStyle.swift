//
//  CategoryStyle.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// Maps a category color key to its Asset Catalog color (DESIGN.md "Category palette").
/// A color is the same in Light and Dark, so a category always looks the same.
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
        case .magenta: return Color(.categoryMagenta)
        case .tan: return Color(.categoryTan)
        case .olive: return Color(.categoryOlive)
        case .brown: return Color(.categoryBrown)
        case .plum: return Color(.categoryPlum)
        case .blush: return Color(.categoryBlush)
        case .violet: return Color(.categoryViolet)
        case .rosewood: return Color(.categoryRosewood)
        case .mustard: return Color(.categoryMustard)
        case .periwinkle: return Color(.categoryPeriwinkle)
        case .stone: return Color(.categoryStone)
        case .cyan: return Color(.categoryCyan)
        case .lilac: return Color(.categoryLilac)
        case .orchid: return Color(.categoryOrchid)
        case .fuchsia: return Color(.categoryFuchsia)
        case .emerald: return Color(.categoryEmerald)
        case .mauve: return Color(.categoryMauve)
        case .tangerine: return Color(.categoryTangerine)
        case .mint: return Color(.categoryMint)
        case .wine: return Color(.categoryWine)
        case .sky: return Color(.categorySky)
        case .pine: return Color(.categoryPine)
        }
    }
}
