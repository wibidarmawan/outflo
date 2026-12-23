//
//  PaletteTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import SwiftUI
import Testing
@testable import Outflo

/// Pins the main palette values to the redesign spec, section 6.1, and keeps text and glyphs readable on it.
@MainActor
@Suite struct PaletteTests {
    // MARK: - Constants

    private nonisolated static let themes: [ColorScheme] = [.light, .dark]
    private static let channelTolerance: Float = 1 / 255
    private static let textContrast = 4.5
    private static let glyphContrast = 3.0

    // MARK: - Tests

    @Test(arguments: themes)
    func paletteMatchesSpec(theme: ColorScheme) {
        let expected: [(name: String, color: Color, light: UInt32, dark: UInt32)] = [
            ("Ground", Color(.ground), 0xFFFFFF, 0x0F1116),
            ("Surface", Color(.surface), 0xF1F3F8, 0x1B1E27),
            ("AccentColor", Color(.accent), 0x1F45FF, 0x8FA4FF),
            ("HeatExpense1", Color(.heatExpense1), 0xDBE2FF, 0x1D2A5E),
            ("HeatExpense5", Color(.heatExpense5), 0x0C23A8, 0xDBE2FF),
            ("HeatIncome5", Color(.heatIncome5), 0x0B7540, 0xA6F3C5),
            ("CategoryBlue", Color(.categoryBlue), 0x269BBA, 0x269BBA),
        ]
        for entry in expected {
            expectColor(entry.color, equals: theme == .dark ? entry.dark : entry.light, in: theme, entry.name)
        }
    }

    @Test(arguments: themes)
    func heatPaletteMapsKindAndLevel(theme: ColorScheme) {
        let expenses: [UInt32] = theme == .dark
            ? [0x1D2A5E, 0x2A3F96, 0x3F5CE0, 0x8FA4FF, 0xDBE2FF]
            : [0xDBE2FF, 0xB3C2FF, 0x8199FF, 0x3F60FF, 0x0C23A8]
        let income: [UInt32] = theme == .dark
            ? [0x17452C, 0x1C6339, 0x23804E, 0x5FCB8E, 0xA6F3C5]
            : [0xDDF7E7, 0xB4EBCB, 0x74D69D, 0x35B272, 0x0B7540]
        for (index, level) in HeatLevel.allCases.enumerated() {
            expectColor(HeatPalette.background(level, kind: .expense), equals: expenses[index], in: theme, "expense \(level)")
            expectColor(HeatPalette.background(level, kind: .income), equals: income[index], in: theme, "income \(level)")
        }
    }

    @Test(arguments: themes)
    func paletteKeepsContrast(theme: ColorScheme) {
        for kind in CategoryKind.allCases {
            for level in HeatLevel.allCases {
                let ratio = contrast(
                    HeatPalette.text(level, kind: kind),
                    HeatPalette.background(level, kind: kind),
                    in: theme
                )
                #expect(ratio >= Self.textContrast, "\(kind) level \(level.rawValue)")
            }
        }

        let chipKeys: [CategoryColorKey?] = CategoryColorKey.allCases + [nil]
        for key in chipKeys {
            let ratio = contrast(Color(.glyphInk), CategoryStyle.color(key), in: theme)
            #expect(ratio >= Self.glyphContrast, "Glyph on \(key?.rawValue ?? "missing")")
        }

        #expect(contrast(Color(.inkSecondary), Color(.ground), in: theme) >= Self.textContrast)
        #expect(contrast(Color(.inkSecondary), Color(.surface), in: theme) >= Self.textContrast)
        #expect(contrast(Color(.incomeText), Color(.surface), in: theme) >= Self.textContrast)
        #expect(contrast(Color(.expenseText), Color(.surface), in: theme) >= Self.textContrast)
        #expect(contrast(Color(.attention), Color(.surface), in: theme) >= Self.textContrast)
    }

    /// A category keeps its color when the theme changes (owner's call, 2026-12-23).
    @Test(arguments: CategoryColorKey.allCases)
    func categoryColorIsTheSameInBothThemes(key: CategoryColorKey) {
        let color = CategoryStyle.color(key)
        #expect(resolve(color, in: .light) == resolve(color, in: .dark))
    }

    @Test func everyCategoryColorIsDifferent() {
        let colors = CategoryColorKey.allCases.map { resolve(CategoryStyle.color($0), in: .light) }
        #expect(Set(colors).count == CategoryColorKey.allCases.count)
    }

    // MARK: - Helpers

    private func expectColor(_ color: Color, equals hex: UInt32, in theme: ColorScheme, _ name: String) {
        let resolved = resolve(color, in: theme)
        #expect(abs(resolved.red - channel(hex, shift: 16)) <= Self.channelTolerance, "\(name) red")
        #expect(abs(resolved.green - channel(hex, shift: 8)) <= Self.channelTolerance, "\(name) green")
        #expect(abs(resolved.blue - channel(hex, shift: 0)) <= Self.channelTolerance, "\(name) blue")
    }

    private func resolve(_ color: Color, in theme: ColorScheme) -> Color.Resolved {
        var environment = EnvironmentValues()
        environment.colorScheme = theme
        return color.resolve(in: environment)
    }

    private func channel(_ hex: UInt32, shift: UInt32) -> Float {
        Float((hex >> shift) & 0xFF) / 255
    }

    /// The WCAG contrast ratio, from 1 to 21.
    private func contrast(_ first: Color, _ second: Color, in theme: ColorScheme) -> Double {
        let luminances = [first, second].map { luminance(resolve($0, in: theme)) }
        let lighter = max(luminances[0], luminances[1])
        let darker = min(luminances[0], luminances[1])
        return (lighter + 0.05) / (darker + 0.05)
    }

    private func luminance(_ color: Color.Resolved) -> Double {
        0.2126 * Double(color.linearRed) + 0.7152 * Double(color.linearGreen) + 0.0722 * Double(color.linearBlue)
    }
}
