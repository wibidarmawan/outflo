//
//  TransferDismissalRepository.swift
//  Domain
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation

/// Persists transfer match pairs the owner dismissed so they are not offered again.
public protocol TransferDismissalRepository: Sendable {
    /// Returns every pair the owner has dismissed.
    func dismissedPairs() -> Set<TransferPair>
    /// Records `pair` as dismissed.
    func dismiss(_ pair: TransferPair)
    /// Forgets every dismissed pair and records `pairs` instead.
    func replaceAll(with pairs: Set<TransferPair>)
}
