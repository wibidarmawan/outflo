//
//  RecordsRepository.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Reads every kind of record together.
public protocol RecordsRepository: Sendable {
    /// Every stored record.
    func all() async throws -> OutfloRecords
}
