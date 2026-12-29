//
//  ExportDocument.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import SwiftUI
import UniformTypeIdentifiers

/// The backup file the system's save screen writes.
nonisolated struct ExportDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.json]

    /// The file's bytes.
    let contents: Data

    /// Creates a document that saves `contents` as they are.
    init(contents: Data) {
        self.contents = contents
    }

    /// Required by `FileDocument`; export only writes.
    init(configuration: ReadConfiguration) throws {
        guard let contents = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.contents = contents
    }

    /// The file the save screen writes: `contents`, unchanged.
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: contents)
    }
}
