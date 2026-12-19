//
//  GetIntakeStatus.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Reads when notifications last arrived.
public struct GetIntakeStatus: Sendable {
    private let intakeStatus: any IntakeStatusRepository

    /// Creates the use case.
    public init(intakeStatus: any IntakeStatusRepository) {
        self.intakeStatus = intakeStatus
    }

    /// Returns the current intake status.
    public func callAsFunction() async throws -> IntakeStatus {
        try await intakeStatus.status()
    }
}
