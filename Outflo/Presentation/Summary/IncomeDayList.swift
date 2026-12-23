//
//  IncomeDayList.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import SwiftUI

/// The Daily view of income: one row per day and category, with a bar compared with the month's largest row.
struct IncomeDayList: View {
    // MARK: - Constants

    private static let rowHeight: CGFloat = 44
    private static let columnSpacing: CGFloat = 8
    private static let lineSpacing: CGFloat = 5
    private static let barHeight: CGFloat = 7
    /// Keeps the bar of a small amount visible.
    private static let minimumBarWidth: CGFloat = 5
    /// Lets a very long amount shrink instead of losing its last digits.
    private static let amountMinimumScale: CGFloat = 0.6

    // MARK: - Properties

    /// The rows, in day order.
    let rows: [IncomeDayRow]
    /// Called with the start of the tapped row's day.
    let onSelect: @MainActor (Date) -> Void
    /// Room for two digits; grows with Dynamic Type.
    @ScaledMetric(relativeTo: .subheadline) private var dayWidth: CGFloat = 22
    @Environment(\.locale) private var locale
    @Environment(\.hidesAmounts) private var hidesAmounts
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.chartProgress) private var progress

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                Button {
                    onSelect(row.day)
                } label: {
                    rowLabel(row, growth: SummaryMotion.barGrowth(dayIndex: index, dayCount: rows.count, progress: progress))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: spokenName(row)))
                .accessibilityValue(Text(verbatim: mask.spoken(MoneyFormatter.string(row.amount, language: language))))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("summary.chart.daily.income")
    }

    // MARK: - Subviews

    private func rowLabel(_ row: IncomeDayRow, growth: Double) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Self.columnSpacing) {
            Text(row.day, format: .dateTime.day())
                .fontWeight(.bold)
                .lineLimit(1)
                .frame(width: dayWidth, alignment: .leading)
            VStack(alignment: .leading, spacing: Self.lineSpacing) {
                nameAndAmount(row)
                bar(row, growth: growth)
            }
        }
        .font(.subheadline)
        .monospacedDigit()
        .foregroundStyle(Color(.ink))
        .frame(minHeight: Self.rowHeight)
        .contentShape(.rect)
    }

    /// The amount moves under the name at accessibility sizes instead of squeezing it.
    private func nameAndAmount(_ row: IncomeDayRow) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Self.columnSpacing))
        return layout {
            Text(verbatim: CategoryDisplayName.name(for: row.category, language: language))
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: mask.shown(MoneyFormatter.plain(row.amount, language: language)))
                .fontWeight(.semibold)
                .lineLimit(1)
                .minimumScaleFactor(Self.amountMinimumScale)
                .contentTransition(.opacity)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
        }
    }

    private func bar(_ row: IncomeDayRow, growth: Double) -> some View {
        GeometryReader { geometry in
            Capsule()
                .fill(CategoryStyle.color(row.category?.displayColorKey))
                .frame(width: max(geometry.size.width * row.fraction, Self.minimumBarWidth) * growth)
        }
        .frame(height: Self.barHeight)
    }

    // MARK: - Text

    /// Hides the amounts while the owner wants that.
    private var mask: AmountMask {
        AmountMask(isHidden: hidesAmounts, language: AppLanguage(locale: locale))
    }

    private var language: AppLanguage {
        AppLanguage(locale: locale)
    }

    /// The day and the category, as VoiceOver reads them.
    private func spokenName(_ row: IncomeDayRow) -> String {
        let day = row.day.formatted(.dateTime.day().month(.wide).locale(locale))
        return "\(day), \(CategoryDisplayName.name(for: row.category, language: language))"
    }
}
