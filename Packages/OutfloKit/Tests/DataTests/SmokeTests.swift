//
//  SmokeTests.swift
//  DataTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Testing
@testable import Data

@Test func dataCompiles() {
    #expect(DataInfo.version == "1")
}
