//
//  AssetsAndDebtsMotion.swift
//  Outflo
//
//  Created by Wibi Darmawan on 24/12/26.
//

import SwiftUI

/// The motion of the Assets & Debts tab: only the owner's own change animates, once, after its sheet has closed.
enum AssetsAndDebtsMotion {
    private static let duration: TimeInterval = 0.34

    /// Cards entering, leaving and moving, and amounts rolling; nil under Reduce Motion, where the list changes at once.
    static func listChange(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .snappy(duration: duration)
    }
}
