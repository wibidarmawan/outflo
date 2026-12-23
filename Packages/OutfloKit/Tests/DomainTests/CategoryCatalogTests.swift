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
        ("Business Expense", CategoryColorKey.tan, "briefcase.fill"),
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
        #expect(business.colorKey == .tan)
        #expect(business.symbolName == "briefcase.fill")
    }

    @Test func newCategoryTakesNextUnusedRotationColor() {
        let existing = knownCategories + [userCategory("Hobby", CategoryCatalog.rotation[0])]
        let style = CategoryCatalog.style(forName: "Health", existing: existing)
        #expect(style.colorKey == CategoryCatalog.rotation[1])
        #expect(style.symbolName == "tag.fill")
    }

    @Test func rotationRepeatsWhenExhausted() {
        let rotation = CategoryCatalog.rotation
        let existing = knownCategories + rotation.enumerated().map { userCategory("User \($0.offset)", $0.element) }
        let style = CategoryCatalog.style(forName: "Another", existing: existing)
        #expect(style.colorKey == rotation[0])
    }

    @Test func rotationNeverUsesAnExpensePresetColor() {
        let presetColors = Set(CategoryPresets.presets(of: .expense).map(\.colorKey))
        #expect(CategoryCatalog.rotation.count == 18)
        #expect(Set(CategoryCatalog.rotation).count == CategoryCatalog.rotation.count)
        #expect(presetColors.isDisjoint(with: CategoryCatalog.rotation))
        #expect(presetColors.union(CategoryCatalog.rotation) == Set(CategoryColorKey.allCases))
    }

    @Test func deletedCategoryFreesItsColor() {
        let rotation = CategoryCatalog.rotation
        let existing = rotation.dropFirst(3).map { userCategory($0.rawValue, $0) } + rotation.prefix(2).map { userCategory($0.rawValue, $0) }
        #expect(CategoryCatalog.style(forName: "Another", existing: existing).colorKey == rotation[2])
    }

    // MARK: - Display color

    @Test func presetShowsItsOwnColorWhateverWasStored() {
        let education = Domain.Category(
            name: "Education", origin: .preset, colorKey: .blue, symbolName: "book.fill", presetKey: "education"
        )
        #expect(education.colorKey == .blue)
        #expect(education.displayColorKey == .magenta)
    }

    /// The migration turns an unmapped myBCA category into the owner's, keeping its name and symbol.
    @Test(arguments: [CategoryOrigin.bca, .user])
    func oldBCACategoryShowsItsPresetsColor(origin: CategoryOrigin) {
        let business = Domain.Category(name: "Business Expense", origin: origin, colorKey: .purple, symbolName: "briefcase.fill")
        #expect(business.displayColorKey == .tan)
    }

    @Test func ownCategoryKeepsItsStoredColor() {
        #expect(userCategory("Hobby", .pink).displayColorKey == .pink)
        #expect(userCategory("Groceries", .teal).displayColorKey == .teal)
    }
}
