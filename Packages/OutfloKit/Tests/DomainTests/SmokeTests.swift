//
//  SmokeTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Testing
@testable import Domain

@Test func domainCompiles() {
    #expect(DomainInfo.version == "1")
}
