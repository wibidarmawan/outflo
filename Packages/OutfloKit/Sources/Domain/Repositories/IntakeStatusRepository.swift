//
//  IntakeStatusRepository.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Stores when notifications last arrived.
public protocol IntakeStatusRepository: Sendable {
    func status() async throws -> IntakeStatus
    /// Records one received notification; `ignored` counts it as dropped.
    func recordReceived(at date: Date, ignored: Bool) async throws
}
