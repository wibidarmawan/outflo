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

    // MARK: - Properties

    @Binding var selection: CategoryPresetSelection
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

    private var columns: [GridItem] {
        // From this size on, two columns would cut the names.
        if dynamicTypeSize >= .xxLarge {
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
        let shape = RoundedRectangle(cornerRadius: SurfaceRadius.card, style: .continuous)

        return Button {
            selection.toggle(preset)
        } label: {
            HStack(spacing: 10) {
                CategoryIcon(colorKey: preset.colorKey, symbolName: preset.symbolName, size: 28)

                VStack(alignment: .leading, spacing: 2) {
                    Text(CategoryDisplayName.name(forPreset: preset, language: language))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color(.ink))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    if isOther {
                        Text("category.other.hint")
                            .font(.caption)
                            .foregroundStyle(Color(.inkSecondary))
                    }
                }
                .layoutPriority(1)

                Spacer(minLength: 4)

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.body)
                    .foregroundStyle(isSelected && !isOther ? Color.accentColor : Color(.inkSecondary))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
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
