//
//  CategoryUseCaseTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct CategoryUseCaseTests {
    @Test func addCategoryRejectsDuplicateNameIgnoringCase() async throws {
        let repository = FakeCategoryRepository()
        let addCategory = AddCategory(categories: repository)

        let hobby = try await addCategory(name: "Hobby")
        #expect(hobby.origin == .user)
        #expect(hobby.colorKey == .pink)
        #expect(hobby.symbolName == CategoryCatalog.defaultSymbolName)

        await #expect(throws: DomainError.duplicateCategoryName) {
            try await addCategory(name: "hOBBY")
        }
        #expect(try await GetCategories(categories: repository)().map(\.name) == ["Hobby"])
    }
}
