//
//  SwiftDataCategoryRepository.swift
//  Data
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation
import SwiftData

/// Stores categories in SwiftData on its own serial model context.
@ModelActor
public actor SwiftDataCategoryRepository: CategoryRepository {
    public func all() throws -> [Domain.Category] {
        try modelContext.fetch(FetchDescriptor<CategoryModel>()).map(\.entity)
    }

    public func category(named name: String) throws -> Domain.Category? {
        var descriptor = FetchDescriptor<CategoryModel>(predicate: #Predicate { $0.name == name })
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first?.entity
    }

    public func save(_ category: Domain.Category) throws {
        if let existing = try model(id: category.id) {
            existing.update(from: category)
        } else {
            modelContext.insert(CategoryModel(category))
        }
        try modelContext.save()
    }

    public func delete(id: UUID) throws {
        guard let existing = try model(id: id) else {
            return
        }
        modelContext.delete(existing)
        try modelContext.save()
    }

    private func model(id: UUID) throws -> CategoryModel? {
        var descriptor = FetchDescriptor<CategoryModel>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }
}
