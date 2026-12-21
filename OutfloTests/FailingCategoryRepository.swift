//
//  FailingCategoryRepository.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Domain
import Foundation

/// A category store whose every operation fails, as when the store can't be written.
struct FailingCategoryRepository: CategoryRepository {
    struct Failure: Error {}

    func all() async throws -> [Domain.Category] {
        throw Failure()
    }

    func save(_ category: Domain.Category) async throws {
        throw Failure()
    }

    func delete(id: UUID) async throws {
        throw Failure()
    }
}
