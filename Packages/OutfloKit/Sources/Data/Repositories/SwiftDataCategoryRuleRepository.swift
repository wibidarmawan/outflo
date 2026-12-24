//
//  SwiftDataCategoryRuleRepository.swift
//  Data
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Domain
import Foundation
import SwiftData

/// Stores learned category rules in SwiftData on its own serial model context.
@ModelActor
public actor SwiftDataCategoryRuleRepository: CategoryRuleRepository {
    public func all() throws -> [CategoryRule] {
        try modelContext.fetch(FetchDescriptor<CategoryRuleModel>()).map(\.entity)
    }

    public func save(_ rule: CategoryRule) throws {
        if let existing = try model(id: rule.id) {
            existing.update(from: rule)
        } else {
            modelContext.insert(CategoryRuleModel(rule))
        }
        try modelContext.commit()
    }

    public func delete(id: UUID) throws {
        guard let existing = try model(id: id) else {
            return
        }
        modelContext.delete(existing)
        try modelContext.commit()
    }

    public func deleteAll(categoryID: UUID) throws {
        let descriptor = FetchDescriptor<CategoryRuleModel>(predicate: #Predicate { $0.categoryID == categoryID })
        let matches = try modelContext.fetch(descriptor)
        guard !matches.isEmpty else {
            return
        }
        for match in matches {
            modelContext.delete(match)
        }
        try modelContext.commit()
    }

    private func model(id: UUID) throws -> CategoryRuleModel? {
        var descriptor = FetchDescriptor<CategoryRuleModel>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }
}
