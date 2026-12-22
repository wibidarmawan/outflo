//
//  IncomeDayRow.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import Foundation

/// One category's income on one day, as a row of the Daily list.
struct IncomeDayRow: Identifiable, Equatable {
    /// The day and the category id; a deleted category keeps its own id, so it never collides with "no category".
    let id: String
    /// The start of the day.
    let day: Date
    /// The category; nil for income without one or with a deleted one.
    let category: Domain.Category?
    let amount: Decimal
    /// `amount` compared with the month's largest row, from 0 to 1.
    let fraction: Double

    /// Returns the rows of `summary` by day, then in the summary's category order; future days with income are included.
    static func rows(from summary: MonthlySummary) -> [IncomeDayRow] {
        let dayParts = summary.days.map { (day: $0.date, parts: summary.categoryParts(of: $0)) }
        let largest = dayParts.flatMap(\.parts).map(\.amount).max() ?? 0
        guard largest > 0 else {
            return []
        }
        return dayParts.flatMap { day, parts in
            parts.map { part in
                IncomeDayRow(
                    id: "\(day.timeIntervalSinceReferenceDate)-\(part.id)",
                    day: day,
                    category: part.category,
                    amount: part.amount,
                    fraction: part.amount.chartValue / largest.chartValue
                )
            }
        }
    }
}

/// One category's part of a day's total.
struct DayCategoryPart: Identifiable {
    /// The category id, or "none" for transactions without a category.
    let id: String
    /// The category; nil when there is none or it was deleted.
    let category: Domain.Category?
    let amount: Decimal
}

extension MonthlySummary {
    private static let uncategorizedID = "none"

    /// Returns a day's total per category, in the summary's category order so every day lists them the same way.
    func categoryParts(of day: DailyTotal) -> [DayCategoryPart] {
        let order = categories.map { $0.category?.id }
        let categoriesByID = Dictionary(
            categories.compactMap { item in item.category.map { ($0.id, $0) } },
            uniquingKeysWith: { first, _ in first }
        )
        return day.byCategory
            .filter { $0.value > 0 }
            .map { categoryID, amount in
                (
                    position: order.firstIndex(of: categoryID) ?? order.count,
                    part: DayCategoryPart(
                        id: categoryID?.uuidString ?? Self.uncategorizedID,
                        category: categoryID.flatMap { categoriesByID[$0] },
                        amount: amount
                    )
                )
            }
            .sorted { ($0.position, $0.part.id) < ($1.position, $1.part.id) }
            .map(\.part)
    }
}
