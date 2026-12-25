//
//  ModelContext+Commit.swift
//  Data
//
//  Created by Wibi Darmawan on 24/12/26.
//

import SwiftData

extension ModelContext {
    /// Saves, or drops every pending change when that fails, so a retry can't read it back or store it twice.
    /// - Throws: the error of the failed save.
    func commit() throws {
        do {
            try save()
        } catch {
            rollback()
            throw error
        }
    }
}
