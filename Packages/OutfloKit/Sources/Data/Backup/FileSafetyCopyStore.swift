//
//  FileSafetyCopyStore.swift
//  Data
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation

/// Keeps the safety copy and the staged copy as two files in one directory.
public final class FileSafetyCopyStore: SafetyCopyStore {
    private enum FileName {
        static let current = "previous.json"
        static let staged = "staged.json"
    }

    /// Readable and writable with the screen locked, so a restore can finish and settle then.
    private static let writingOptions: Data.WritingOptions = [.atomic, .completeFileProtectionUntilFirstUserAuthentication]

    private let directory: URL
    private var currentURL: URL { directory.appending(path: FileName.current) }
    private var stagedURL: URL { directory.appending(path: FileName.staged) }

    /// Creates the store; `directory` is made when a copy is first staged.
    public init(directory: URL) {
        self.directory = directory
    }

    public func current() throws -> Data? {
        try contents(of: currentURL)
    }

    public func savedAt() -> Date? {
        let attributes = try? FileManager.default.attributesOfItem(atPath: currentURL.path(percentEncoded: false))
        return attributes?[.modificationDate] as? Date
    }

    public func stage(_ contents: Data) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try contents.write(to: stagedURL, options: Self.writingOptions)
    }

    public func staged() throws -> Data? {
        try contents(of: stagedURL)
    }

    public func promoteStaged() throws {
        // `rename` swaps the file in one step and keeps the staged file's own modification date.
        let errorCode = stagedURL.withUnsafeFileSystemRepresentation { staged in
            currentURL.withUnsafeFileSystemRepresentation { current in
                guard let staged, let current else { return EINVAL }
                // Read `errno` at once: any later call may change it.
                return rename(staged, current) == 0 ? 0 : errno
            }
        }
        guard errorCode == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errorCode) ?? .EIO)
        }
    }

    public func discardStaged() throws {
        do {
            try FileManager.default.removeItem(at: stagedURL)
        } catch CocoaError.fileNoSuchFile {
            return
        }
    }

    /// The file's contents, or nil when there is no file; any other failure throws.
    private func contents(of url: URL) throws -> Data? {
        do {
            return try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
    }
}
