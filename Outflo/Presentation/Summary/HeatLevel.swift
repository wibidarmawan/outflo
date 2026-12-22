//
//  HeatLevel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

/// How large a calendar day's total is, from the smallest amounts to the largest.
enum HeatLevel: Int, CaseIterable, Sendable {
    case one = 1, two, three, four, five
}
