//
//  OwnerReceiptTests.swift
//  DataTests
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import Foundation
import Testing
import UniformTypeIdentifiers
@testable import Data

/// A tool, not a check: prints what Vision reads in the owner's own receipts, and what Outflo takes from it.
/// Set `OUTFLO_RECEIPTS_DIR` to a folder outside the repository to run it.
@Suite struct OwnerReceiptTests {
    private static let folderPath = ProcessInfo.processInfo.environment["OUTFLO_RECEIPTS_DIR"]

    @Test(.enabled(if: folderPath != nil))
    func printsRowsAndSuggestionOfEveryImage() async throws {
        let folder = URL(filePath: try #require(Self.folderPath), directoryHint: .isDirectory)
        let images = try Self.images(in: folder)
        #expect(!images.isEmpty)

        let recognizer = VisionReceiptTextRecognizer()
        let extract = ExtractReceipt(calendar: .current, now: { Date() })
        for image in images {
            print("=== \(image.lastPathComponent)")
            do {
                let rows = try await recognizer.rows(in: Data(contentsOf: image))
                rows.forEach { print($0) }
                let suggestion = extract(rows: rows)
                print("--> amount: \(suggestion.amount?.description ?? "none")")
                print("--> store: \(suggestion.store ?? "none")")
                print("--> date: \(suggestion.date.formatted(date: .abbreviated, time: .shortened))")
            } catch {
                print("(could not be read: \(error))")
            }
        }
    }

    private static func images(in folder: URL) throws -> [URL] {
        try FileManager.default
            .contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { UTType(filenameExtension: $0.pathExtension)?.conforms(to: .image) == true }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }
}
