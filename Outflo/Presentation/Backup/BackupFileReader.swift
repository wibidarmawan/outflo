//
//  BackupFileReader.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Reads a backup file the owner picked.
nonisolated struct BackupFileReader: Sendable {
    /// Reads a picked file off the main actor, waiting for iCloud Drive to download it.
    /// - Throws: when the file can't be downloaded or read.
    @concurrent
    func contents(of url: URL) async throws -> Data {
        // False means the file needs no permission, such as one in the app's own folder; a real refusal fails the read.
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer {
            if hasAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }
        var coordinationError: NSError?
        var reading: Result<Data, any Error> = .failure(CocoaError(.fileReadUnknown))
        NSFileCoordinator().coordinate(readingItemAt: url, error: &coordinationError) { readableURL in
            reading = Result { try Data(contentsOf: readableURL) }
        }
        if let coordinationError {
            throw coordinationError
        }
        return try reading.get()
    }
}
