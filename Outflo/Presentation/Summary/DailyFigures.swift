//
//  DailyFigures.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import SwiftUI

/// "Average 101,555/day" and "Highest 305,000" above the Daily view, on two lines when they don't fit on one.
struct DailyFigures: View {
    // MARK: - Constants

    private static let averageKey = "summary.average %@"
    private static let peakKey = "summary.peak %@"
    private static let minimumGap: CGFloat = 12
    private static let stackedSpacing: CGFloat = 2

    // MARK: - Properties

    /// The month's numbers.
    let summary: MonthlySummary
    @Environment(\.locale) private var locale
    @Environment(\.hidesAmounts) private var hidesAmounts

    // MARK: - Body

    var body: some View {
        let language = AppLanguage(locale: locale)
        let peakTotal = summary.peakDay?.total ?? 0
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                average(language: language)
                Spacer(minLength: Self.minimumGap)
                peak(peakTotal, language: language)
            }
            VStack(alignment: .leading, spacing: Self.stackedSpacing) {
                average(language: language)
                peak(peakTotal, language: language)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.subheadline)
        .monospacedDigit()
        .contentTransition(.opacity)
        .foregroundStyle(Color(.inkSecondary))
        .accessibilityElement(children: .combine)
    }

    // MARK: - Subviews

    private func average(language: AppLanguage) -> some View {
        figure(
            Self.averageKey,
            shown: mask.shown(MoneyFormatter.plainWhole(summary.averagePerDay, language: language)),
            spoken: mask.spoken(MoneyFormatter.wholeString(summary.averagePerDay, language: language)),
            language: language
        )
    }

    private func peak(_ total: Decimal, language: AppLanguage) -> some View {
        figure(
            Self.peakKey,
            shown: mask.shown(MoneyFormatter.plain(total, language: language)),
            spoken: mask.spoken(MoneyFormatter.string(total, language: language)),
            language: language
        )
    }

    private func figure(_ key: String, shown: String, spoken: String, language: AppLanguage) -> some View {
        Text(Self.emphasized(key, amount: shown, language: language))
            // A label has to be plain text, so only the characters are passed on.
            .accessibilityLabel(Text(verbatim: String(Self.emphasized(key, amount: spoken, language: language).characters)))
    }

    // MARK: - Text

    /// Hides the amounts while the owner wants that.
    private var mask: AmountMask {
        AmountMask(isHidden: hidesAmounts, language: AppLanguage(locale: locale))
    }

    /// Fills `amount` into the translation of `key`, whose Markdown marks the amount bold, and gives that part the main text color.
    static func emphasized(_ key: String, amount: String, language: AppLanguage) -> AttributedString {
        let markdown = String(format: Localizer.string(key, language: language), amount)
        guard var text = try? AttributedString(markdown: markdown) else {
            return AttributedString(markdown)
        }
        for run in text.runs where run.inlinePresentationIntent?.contains(.stronglyEmphasized) == true {
            text[run.range].foregroundColor = Color(.ink)
        }
        return text
    }
}
