//
//  Decimal+Chart.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

extension Decimal {
    /// The value as a `Double`, for chart geometry only; amounts shown as text stay `Decimal`.
    var chartValue: Double {
        NSDecimalNumber(decimal: self).doubleValue
    }
}
