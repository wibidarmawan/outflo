//
//  StoreUnavailableError.swift
//  Outflo
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Foundation

/// Thrown to Shortcuts when the data store did not open, so a notification is refused instead of kept in memory.
nonisolated struct StoreUnavailableError: Error, CustomLocalizedStringResourceConvertible {
    /// The message Shortcuts shows for the failed action.
    var localizedStringResource: LocalizedStringResource {
        "Outflo couldn't open its data, so this myBCA notification wasn't saved. Restart Outflo, then add the transaction with +."
    }
}
