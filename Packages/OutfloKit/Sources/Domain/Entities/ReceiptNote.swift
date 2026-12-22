//
//  ReceiptNote.swift
//  Domain
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation

/// Builds the note of a scanned or merged transaction.
public enum ReceiptNote {
    private static let separator = " · "

    /// Joins the existing note, the store and the form's note, leaving out empty and repeated parts.
    /// - Returns: The note, or nil when nothing is left.
    public static func combined(existing: String?, store: String?, note: String?) -> String? {
        let parts = [existing, store, note]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .reduce(into: [String]()) { kept, part in
                let isRepeated = kept.contains { $0.range(of: part, options: .caseInsensitive) != nil }
                if !isRepeated { kept.append(part) }
            }
        return parts.isEmpty ? nil : parts.joined(separator: separator)
    }
}
