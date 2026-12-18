//
//  DomainError.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Rule violations reported by use cases.
public enum DomainError: Error, Equatable, Sendable {
    case missingAmount
    case invalidAmount
    case duplicateCategoryName
    case notFound
}
