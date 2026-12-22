//
//  KeywordText.swift
//  Domain
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation

/// Finds keywords in text as whole words, ignoring case.
public enum KeywordText {
    /// Returns where `keyword` first appears in `text`, or nil when it doesn't.
    public static func range(of keyword: String, in text: String) -> Range<String.Index>? {
        let escaped = NSRegularExpression.escapedPattern(for: keyword)
        let pattern = #"(?<![\p{L}\p{N}])"# + escaped + #"(?![\p{L}\p{N}])"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else {
            return nil
        }
        let fullRange = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: fullRange) else {
            return nil
        }
        return Range(match.range, in: text)
    }

    /// Whether `text` contains at least one of `keywords`.
    public static func containsAny(_ keywords: [String], in text: String) -> Bool {
        keywords.contains { range(of: $0, in: text) != nil }
    }
}
