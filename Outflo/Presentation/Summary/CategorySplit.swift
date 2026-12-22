//
//  CategorySplit.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain

/// Splits the month's categories into the ones beside the donut and the rows below it, keeping their order.
struct CategorySplit {
    /// How many categories fit beside the donut.
    static let besideLimit = 4

    let beside: [CategoryTotal]
    let below: [CategoryTotal]

    /// Splits `categories`, highest first.
    init(_ categories: [CategoryTotal]) {
        beside = Array(categories.prefix(Self.besideLimit))
        below = Array(categories.dropFirst(Self.besideLimit))
    }
}
