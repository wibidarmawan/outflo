//
//  CompactList.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

/// How much of a type's list shows before the owner opens the rest.
enum CompactList {
    /// Items that always show.
    static let topCount = 3

    /// Returns how many items a collapsed list shows: the top ones and every overdue one, which are sorted first.
    /// - Returns: nil when that would hide at most one item, so the list shows everything.
    static func collapsedCount(total: Int, overdue: Int) -> Int? {
        let shownCount = max(topCount, overdue)
        return total - shownCount > 1 ? shownCount : nil
    }
}
