//
//  SafetyCopyStore.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// The data from before the last restore, and the staged copy of a restore that is running.
public protocol SafetyCopyStore: Sendable {
    /// The safety copy, or nil when there is none.
    func current() throws -> Data?
    /// When `current` was made, or nil when there is none.
    func savedAt() -> Date?
    /// Keeps `contents` aside, leaving `current` as it is.
    func stage(_ contents: Data) throws
    /// The staged copy, or nil when there is none.
    func staged() throws -> Data?
    /// Makes the staged copy replace `current` in one step; throws when nothing is staged.
    func promoteStaged() throws
    /// Removes the staged copy, if there is one.
    func discardStaged() throws
}
