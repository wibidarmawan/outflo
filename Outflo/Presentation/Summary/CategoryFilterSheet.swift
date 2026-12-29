//
//  CategoryFilterSheet.swift
//  Outflo
//
//  Created by Wibi Darmawan on 29/12/26.
//

import Domain
import SwiftUI

/// The day's categories with their totals; a tap shows or hides one in the list behind the sheet at once.
struct CategoryFilterSheet: View {
    // MARK: - Constants

    private static let rowSpacing: CGFloat = 12
    private static let minimumTapHeight: CGFloat = 44
    /// Lets a very long amount shrink instead of losing its last digits.
    private static let amountMinimumScale: CGFloat = 0.6

    // MARK: - Properties

    /// The ViewModel of the list behind the sheet.
    let viewModel: CategoryTransactionsViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Body

    var body: some View {
        NavigationStack {
            List {
                Section {
                    // Uncategorized is the one entry with a nil id.
                    ForEach(viewModel.categoryTotals, id: \.category?.id) { item in
                        categoryRow(item)
                    }
                } header: {
                    header
                }
                .surfaceRows()
            }
            .listStyle(.insetGrouped)
            .groundBackground()
            .navigationTitle(Text("summary.mode.categories"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    SheetPrimaryButton(titleKey: "setup.done", isEnabled: true) {
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    // MARK: - Subviews

    private var header: some View {
        HStack(spacing: Self.rowSpacing) {
            Text("filter.selected \(viewModel.selectedCategoryCount) \(viewModel.categoryTotals.count)")
                .foregroundStyle(Color(.inkSecondary))
                .monospacedDigit()
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                withAnimation(CategoryFilterMotion.change(reduceMotion: reduceMotion)) {
                    viewModel.toggleAll()
                }
            } label: {
                Text(viewModel.isFiltered ? "filter.selectAll" : "filter.unselectAll")
                    .fontWeight(.semibold)
                    .frame(minHeight: Self.minimumTapHeight)
                    .contentShape(.rect)
            }
        }
        .font(.subheadline)
        .textCase(nil)
    }

    private func categoryRow(_ item: CategoryTotal) -> some View {
        let language = AppLanguage(locale: locale)
        let isSelected = viewModel.isSelected(item)
        return Button {
            withAnimation(CategoryFilterMotion.change(reduceMotion: reduceMotion)) {
                viewModel.toggle(item)
            }
        } label: {
            HStack(spacing: Self.rowSpacing) {
                CategoryIcon(category: item.category)
                    .accessibilityHidden(true)
                Text(verbatim: CategoryDisplayName.name(for: item.category, language: language))
                    .font(.body.weight(.semibold))
                    // `Color(.ink)`: a plain `.primary` would take the button's accent tint.
                    .foregroundStyle(Color(.ink))
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: MoneyFormatter.string(item.total, language: language))
                    .font(.subheadline)
                    .foregroundStyle(Color(.inkSecondary))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(Self.amountMinimumScale)
                    .layoutPriority(1)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Color.accentColor : Color(.inkSecondary))
                    .accessibilityHidden(true)
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Motion

/// How the list and its total follow the filter.
enum CategoryFilterMotion {
    private static let duration: TimeInterval = 0.34

    /// Rows entering and leaving while the total rolls; nil under Reduce Motion, because a List can't fade a row without sliding the rest.
    static func change(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .snappy(duration: duration)
    }
}
