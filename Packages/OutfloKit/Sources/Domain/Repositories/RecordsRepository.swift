//
//  RecordsRepository.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Reads and replaces every kind of record together.
public protocol RecordsRepository: Sendable {
    /// Every stored record.
    func all() async throws -> OutfloRecords
    /// Replaces every stored record with `records` in one save; when it throws, nothing has changed.
    func replaceAll(with records: OutfloRecords) async throws
}
