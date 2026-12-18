//
//  StoreChangeSignal.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation
import SwiftData

/// Tells ViewModels to reload after any SwiftData save, including saves by the App Intent.
final class StoreChangeSignal {
    /// A stream that yields once per `ModelContext.didSave` notification until the consumer stops listening.
    func changes() -> AsyncStream<Void> {
        AsyncStream { continuation in
            let listener = Task {
                for await _ in NotificationCenter.default.notifications(named: ModelContext.didSave) {
                    continuation.yield()
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in
                listener.cancel()
            }
        }
    }
}
