//
//  LookalikeLetters.swift
//  Domain
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation

/// Turns Cyrillic and Greek capitals that Vision mistakes for Latin letters back into Latin ones.
enum LookalikeLetters {
    /// Written as code points, because the letters can't be told apart in source.
    private static let latinByLookalike: [Character: Character] = [
        // Cyrillic
        "\u{0410}": "A", "\u{0412}": "B", "\u{0415}": "E", "\u{041A}": "K", "\u{041C}": "M", "\u{041D}": "H",
        "\u{041E}": "O", "\u{0420}": "P", "\u{0421}": "C", "\u{0422}": "T", "\u{0425}": "X", "\u{0406}": "I",
        // Greek
        "\u{0391}": "A", "\u{0392}": "B", "\u{0395}": "E", "\u{0396}": "Z", "\u{0397}": "H", "\u{0399}": "I",
        "\u{039A}": "K", "\u{039C}": "M", "\u{039D}": "N", "\u{039F}": "O", "\u{03A1}": "P", "\u{03A4}": "T",
        "\u{03A5}": "Y", "\u{03A7}": "X",
    ]

    /// Returns `text` with every lookalike capital replaced.
    static func replaced(in text: String) -> String {
        String(text.map { latinByLookalike[$0] ?? $0 })
    }
}
