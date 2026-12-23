//
//  CategoryDonutChart.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Charts
import Domain
import SwiftUI

/// The Categories chart: a donut of category colors with the compact month total and the average per day in its center.
struct CategoryDonutChart: View {
    // MARK: - Constants

    private static let innerRadiusRatio: CGFloat = 0.72
    private static let angularInset: CGFloat = 1.5
    /// How much of the hollow center's width the total may use.
    private static let centerWidthRatio: CGFloat = 0.82
    private static let centerMinimumScale: CGFloat = 0.5
    private static let averageLineLimit = 2
    private static let averageKey = "summary.averagePerDay %@"

    // MARK: - Properties

    /// The month's numbers; `categories` are drawn in order, highest first.
    let summary: MonthlySummary
    /// Called with the tapped slice's category total.
    let onSelect: @MainActor (CategoryTotal) -> Void
    @State private var selectedAngle: Double?
    @Environment(\.locale) private var locale
    @Environment(\.chartProgress) private var progress

    // MARK: - Body

    var body: some View {
        let language = AppLanguage(locale: locale)
        GeometryReader { geometry in
            ZStack {
                chart(language: language)
                    .mask(DonutSweep(progress: progress))
                centerLabel(language: language)
                    .frame(width: min(geometry.size.width, geometry.size.height) * Self.innerRadiusRatio * Self.centerWidthRatio)
                    .accessibilitySortPriority(1)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }

    // MARK: - Subviews

    private func chart(language: AppLanguage) -> some View {
        Chart(Array(summary.categories.enumerated()), id: \.offset) { _, item in
            SectorMark(
                angle: .value("Total", item.total.chartValue),
                innerRadius: .ratio(Self.innerRadiusRatio),
                angularInset: Self.angularInset
            )
            .foregroundStyle(CategoryStyle.color(item.category?.displayColorKey))
        }
        .chartLegend(.hidden)
        .chartAngleSelection(value: $selectedAngle)
        .chartGesture { proxy in
            SpatialTapGesture().onEnded { tap in
                proxy.selectAngleValue(at: proxy.angle(at: tap.location))
            }
        }
        .onChange(of: selectedAngle) { _, angle in
            guard let angle else {
                return
            }
            selectedAngle = nil
            guard let item = category(at: angle) else {
                return
            }
            onSelect(item)
        }
        .accessibilityLabel(Text(chartLabelKey))
        .accessibilityChildren {
            // One VoiceOver element per slice, which opens its list like a tap does.
            ForEach(Array(summary.categories.enumerated()), id: \.offset) { _, item in
                Rectangle()
                    .accessibilityLabel(CategoryDisplayName.name(for: item.category, language: language))
                    .accessibilityValue(item.spokenValue(language: language))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { onSelect(item) }
            }
        }
    }

    private func centerLabel(language: AppLanguage) -> some View {
        // No visible "Spent" label (an eyebrow over the amount; Daily shows the total bare too).
        // VoiceOver still hears it as the label.
        VStack(spacing: 2) {
            Text(verbatim: MoneyFormatter.compactTotal(summary.total, language: language))
                .font(.title3.bold())
                .foregroundStyle(Color(.ink))
                .lineLimit(1)
            Text("summary.averagePerDay \(MoneyFormatter.plainWhole(summary.averagePerDay, language: language))")
                .font(.caption)
                .foregroundStyle(Color(.inkSecondary))
                .lineLimit(Self.averageLineLimit)
        }
        .monospacedDigit()
        .minimumScaleFactor(Self.centerMinimumScale)
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(totalLabelKey))
        .accessibilityValue(Text(verbatim: spokenTotal(language: language)))
    }

    // MARK: - Helpers

    /// What VoiceOver calls the chart, for the kind shown.
    private var chartLabelKey: LocalizedStringKey {
        switch summary.kind {
        case .expense: "summary.chart.categories"
        case .income: "summary.chart.categories.income"
        }
    }

    /// What VoiceOver hears before the center total, for the kind shown.
    private var totalLabelKey: LocalizedStringKey {
        switch summary.kind {
        case .expense: "summary.spent"
        case .income: "summary.received"
        }
    }

    /// The slice whose angular range holds `angle`, measured in the same units as the totals.
    private func category(at angle: Double) -> CategoryTotal? {
        var runningTotal = 0.0
        for item in summary.categories {
            runningTotal += item.total.chartValue
            if angle <= runningTotal {
                return item
            }
        }
        return summary.categories.last
    }

    /// The full total and average, with "Rp", for VoiceOver.
    private func spokenTotal(language: AppLanguage) -> String {
        let total = MoneyFormatter.string(summary.total, language: language)
        let average = MoneyFormatter.wholeString(summary.averagePerDay, language: language)
        return "\(total), \(String(format: Localizer.string(Self.averageKey, language: language), average))"
    }
}
