//
//  UserDefaultsTransferDismissalRepository.swift
//  Data
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Domain
import Foundation

/// Stores dismissed transfer match pairs in UserDefaults as `"outgoingUUID|incomingUUID"` strings.
public final class UserDefaultsTransferDismissalRepository: TransferDismissalRepository, @unchecked Sendable {
    private enum Key {
        static let dismissedTransferPairs = "dismissedTransferPairs"
    }

    private static let separator: Character = "|"

    private let defaults: UserDefaults

    /// Creates the repository.
    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    public func dismissedPairs() -> Set<TransferPair> {
        let entries = defaults.stringArray(forKey: Key.dismissedTransferPairs) ?? []
        return Set(entries.compactMap(Self.decode))
    }

    public func dismiss(_ pair: TransferPair) {
        var pairs = dismissedPairs()
        guard pairs.insert(pair).inserted else {
            return
        }
        replaceAll(with: pairs)
    }

    public func replaceAll(with pairs: Set<TransferPair>) {
        defaults.set(pairs.map(Self.encode), forKey: Key.dismissedTransferPairs)
    }

    // MARK: - Coding

    private static func encode(_ pair: TransferPair) -> String {
        "\(pair.outgoingID.uuidString)\(separator)\(pair.incomingID.uuidString)"
    }

    private static func decode(_ entry: String) -> TransferPair? {
        let parts = entry.split(separator: separator, omittingEmptySubsequences: false)
        guard parts.count == 2,
              let outgoingID = UUID(uuidString: String(parts[0])),
              let incomingID = UUID(uuidString: String(parts[1])) else {
            return nil
        }
        return TransferPair(outgoingID: outgoingID, incomingID: incomingID)
    }
}
