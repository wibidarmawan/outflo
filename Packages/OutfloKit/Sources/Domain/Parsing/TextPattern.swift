//
//  TextPattern.swift
//  Domain
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation

/// A regular expression whose matches come back as ranges of the searched string.
struct TextPattern {
    /// One match: the whole range first, then each capture group.
    typealias Match = [Range<String.Index>?]

    private let expression: NSRegularExpression?

    /// Creates a case-insensitive pattern. An invalid one matches nothing.
    init(_ pattern: String) {
        expression = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive)
    }

    /// Returns every match in `text`, from left to right.
    func matches(in text: String) -> [Match] {
        guard let expression else { return [] }
        return expression
            .matches(in: text, range: NSRange(text.startIndex..., in: text))
            .map { match in (0..<match.numberOfRanges).map { Range(match.range(at: $0), in: text) } }
    }

    /// Whether `text` contains the pattern.
    func isFound(in text: String) -> Bool {
        !matches(in: text).isEmpty
    }
}
