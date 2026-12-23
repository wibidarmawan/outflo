//
//  CategoryPresetGrid.swift
//  Outflo
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Domain
import SwiftUI

/// Multi-select grid of expense and income category presets shared by onboarding and What's New.
struct CategoryPresetGrid: View {
    // MARK: - Constants

    private static let gridSpacing: CGFloat = 10
    private static let sectionSpacing: CGFloat = 24
    private static let nameLineLimit = 2
    /// How far a tile's text shrinks before it would be cut.
    private static let textMinimumScale: CGFloat = 0.6

    // MARK: - Properties

    @Binding var selection: CategoryPresetSelection
    /// Every tile has this height, with room for two lines; it grows with the text size.
    @ScaledMetric(relativeTo: .subheadline) private var tileHeight: CGFloat = 64
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates a preset grid bound to `selection`.
    init(selection: Binding<CategoryPresetSelection>) {
        _selection = selection
    }

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: Self.sectionSpacing) {
            section(for: .expense, titleKey: "summary.kind.expense")
            section(for: .income, titleKey: "summary.kind.income")
        }
    }

    // MARK: - Subviews

    /// From `xxLarge` on, two columns are too narrow for the names.
    private var hasOneColumn: Bool {
        dynamicTypeSize >= .xxLarge
    }

    private var columns: [GridItem] {
        if hasOneColumn {
            return [GridItem(.flexible())]
        }
        return [
            GridItem(.flexible(), spacing: Self.gridSpacing),
            GridItem(.flexible(), spacing: Self.gridSpacing),
        ]
    }

    private func section(for kind: CategoryKind, titleKey: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(titleKey)
                .font(.headline)
                .foregroundStyle(Color(.ink))

            LazyVGrid(columns: columns, spacing: Self.gridSpacing) {
                ForEach(CategoryPresets.presets(of: kind), id: \.self) { preset in
                    presetTile(preset)
                }
            }
        }
    }

    private func presetTile(_ preset: CategoryPreset) -> some View {
        let isOther = preset.key == CategoryPresets.otherKey
        let isSelected = selection.contains(preset)
        let language = AppLanguage(locale: locale)
        let name = CategoryDisplayName.name(forPreset: preset, language: language)
        // A lone word would break in the middle, so it shrinks instead; longer names take two lines.
        // Other's second line is its hint.
        let staysOnOneLine = isOther || !name.contains(" ")
        let shape = RoundedRectangle(cornerRadius: SurfaceRadius.card, style: .continuous)

        return Button {
            selection.toggle(preset)
        } label: {
            HStack(spacing: 10) {
                CategoryIcon(colorKey: preset.colorKey, symbolName: preset.symbolName, size: 28)

                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: name)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color(.ink))
                        .multilineTextAlignment(.leading)
                        .lineLimit(staysOnOneLine ? 1 : Self.nameLineLimit)

                    if isOther {
                        Text("category.other.hint")
                            .font(.caption)
                            .foregroundStyle(Color(.inkSecondary))
                            .lineLimit(1)
                    }
                }
                .minimumScaleFactor(Self.textMinimumScale)
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.body)
                    .foregroundStyle(isSelected && !isOther ? Color.accentColor : Color(.inkSecondary))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: tileHeight)
            .background(Color(.surface))
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(
                    isSelected && !isOther ? Color.accentColor : Color(.hairline),
                    lineWidth: isSelected && !isOther ? 1.5 : 0.5
                )
            }
        }
        .buttonStyle(.plain)
        .disabled(isOther)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
