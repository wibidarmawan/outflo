//
//  CategoryIcon.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// A category's SF Symbol in a continuous rounded square of its color.
struct CategoryIcon: View {
    // MARK: - Constants

    private static let cornerRatio: CGFloat = 0.22
    private static let glyphRatio: CGFloat = 0.5
    private static let missingSymbol = "questionmark"

    // MARK: - Properties

    private let category: Domain.Category?
    private let baseSize: CGFloat
    @ScaledMetric private var scale: CGFloat = 1
    @Environment(\.locale) private var locale

    /// Creates an icon chip.
    /// - Parameters:
    ///   - category: the category; nil draws a gray question mark.
    ///   - size: the side length at the default text size; it scales with Dynamic Type.
    init(category: Domain.Category?, size: CGFloat = 28) {
        self.category = category
        baseSize = size
    }

    // MARK: - Body

    var body: some View {
        let side = baseSize * scale
        Image(systemName: category?.symbolName ?? Self.missingSymbol)
            .font(.system(size: side * Self.glyphRatio, weight: .semibold))
            .foregroundStyle(CategoryStyle.glyphColor(category?.colorKey))
            .frame(width: side, height: side)
            .background(CategoryStyle.color(category?.colorKey), in: .rect(cornerRadius: side * Self.cornerRatio, style: .continuous))
            .accessibilityElement()
            .accessibilityLabel(CategoryDisplayName.name(for: category, language: AppLanguage(locale: locale)))
    }
}
