//
//  RupiahTextTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import Foundation
import Testing

@Suite struct RupiahTextTests {
    @Test(arguments: [
        ("1,250,000.00", Decimal(1_250_000)),
        ("1.250.000", Decimal(1_250_000)),
        ("1.250.000,00", Decimal(1_250_000)),
        ("12.765", Decimal(12_765)),
        ("7,50", Decimal(sign: .plus, exponent: -1, significand: 75)),
        ("", nil),
    ] as [(String, Decimal?)])
    func readsBothNumberFormats(digits: String, expected: Decimal?) {
        #expect(RupiahText.decimal(from: digits) == expected)
    }
}
