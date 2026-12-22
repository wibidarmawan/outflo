//
//  HeatPalette.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import SwiftUI

/// Maps a calendar day's level and kind to its Asset Catalog colors: blue for expenses, green for income.
enum HeatPalette {
    /// The cell color of a day at `level`.
    static func background(_ level: HeatLevel, kind: CategoryKind) -> Color {
        switch (kind, level) {
        case (.expense, .one): return Color(.heatExpense1)
        case (.expense, .two): return Color(.heatExpense2)
        case (.expense, .three): return Color(.heatExpense3)
        case (.expense, .four): return Color(.heatExpense4)
        case (.expense, .five): return Color(.heatExpense5)
        case (.income, .one): return Color(.heatIncome1)
        case (.income, .two): return Color(.heatIncome2)
        case (.income, .three): return Color(.heatIncome3)
        case (.income, .four): return Color(.heatIncome4)
        case (.income, .five): return Color(.heatIncome5)
        }
    }

    /// The color of the date and amount on `background(_:kind:)`.
    static func text(_ level: HeatLevel, kind: CategoryKind) -> Color {
        switch (kind, level) {
        case (.expense, .one): return Color(.heatExpense1Text)
        case (.expense, .two): return Color(.heatExpense2Text)
        case (.expense, .three): return Color(.heatExpense3Text)
        case (.expense, .four): return Color(.heatExpense4Text)
        case (.expense, .five): return Color(.heatExpense5Text)
        case (.income, .one): return Color(.heatIncome1Text)
        case (.income, .two): return Color(.heatIncome2Text)
        case (.income, .three): return Color(.heatIncome3Text)
        case (.income, .four): return Color(.heatIncome4Text)
        case (.income, .five): return Color(.heatIncome5Text)
        }
    }
}
