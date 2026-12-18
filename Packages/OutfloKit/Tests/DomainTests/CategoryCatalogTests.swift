//
//  CategoryCatalogTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct CategoryCatalogTests {
    private let knownCategories: [Domain.Category] = [
        ("Business Expense", CategoryColorKey.purple, "briefcase.fill"),
        ("Groceries", .green, "cart.fill"),
        ("Food & Beverage", .orange, "fork.knife"),
        ("Transportation", .blue, "car.fill"),
        ("Utilities", .yellow, "bolt.fill"),
    ].map { Domain.Category(id: UUID(), name: $0.0, origin: .bca, colorKey: $0.1, symbolName: $0.2) }

    private func userCategory(_ name: String, _ colorKey: CategoryColorKey) -> Domain.Category {
        Domain.Category(id: UUID(), name: name, origin: .user, colorKey: colorKey, symbolName: "tag.fill")
    }

    @Test func knownBCACategoriesGetAssignedStyles() {
        let utilities = CategoryCatalog.style(forName: "Utilities", existing: [])
        #expect(utilities.colorKey == .yellow)
        #expect(utilities.symbolName == "bolt.fill")

        let business = CategoryCatalog.style(forName: "Business Expense", existing: [])
        #expect(business.colorKey == .purple)
        #expect(business.symbolName == "briefcase.fill")
    }

    @Test func newCategoryTakesNextUnusedRotationColor() {
        let existing = knownCategories + [userCategory("Hobby", .pink)]
        let style = CategoryCatalog.style(forName: "Health", existing: existing)
        #expect(style.colorKey == .teal)
        #expect(style.symbolName == "tag.fill")
    }

    @Test func rotationRepeatsWhenExhausted() {
        let rotation: [CategoryColorKey] = [.pink, .teal, .indigo, .mint, .cyan, .brown]
        let existing = knownCategories + rotation.enumerated().map { userCategory("User \($0.offset)", $0.element) }
        let style = CategoryCatalog.style(forName: "Another", existing: existing)
        #expect(style.colorKey == .pink)
    }
}
