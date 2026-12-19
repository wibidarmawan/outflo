//
//  GetWallets.swift
//  Domain
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Foundation

/// Lists the wallets in display order.
public struct GetWallets: Sendable {
    private let wallets: any WalletRepository

    /// Creates the use case.
    public init(wallets: any WalletRepository) {
        self.wallets = wallets
    }

    /// Returns banks, e-wallets, cash, then other wallets, each group sorted by name.
    public func callAsFunction() async throws -> [Wallet] {
        try await wallets.all().sorted(by: Self.isOrderedBefore)
    }

    private static func isOrderedBefore(_ first: Wallet, _ second: Wallet) -> Bool {
        let firstTypeIndex = WalletType.allCases.firstIndex(of: first.type) ?? WalletType.allCases.endIndex
        let secondTypeIndex = WalletType.allCases.firstIndex(of: second.type) ?? WalletType.allCases.endIndex
        guard firstTypeIndex == secondTypeIndex else {
            return firstTypeIndex < secondTypeIndex
        }
        return first.name.localizedStandardCompare(second.name) == .orderedAscending
    }
}
