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
    private let center: NotificationCenter

    /// Creates a signal that listens on `center` (the default center in the app; a private one in tests).
    init(center: NotificationCenter = .default) {
        self.center = center
    }

    /// A stream that yields once per `ModelContext.didSave` notification until the consumer stops listening.
    /// - Parameter yieldsAtStart: also yields once as soon as it listens, for a consumer that may have missed a save before.
    func changes(yieldsAtStart: Bool = false) -> AsyncStream<Void> {
        AsyncStream { continuation in
            let listener = Task { [center] in
                // Listening starts here, before the first yield, so no save can fall between the two.
                let saves = center.notifications(named: ModelContext.didSave)
                if yieldsAtStart {
                    continuation.yield()
                }
                for await _ in saves {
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
