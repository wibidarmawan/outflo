//
//  VisionReceiptTextRecognizer.swift
//  Data
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import Foundation
import Vision

/// Reads receipt text on the device with Vision.
public struct VisionReceiptTextRecognizer: ReceiptTextRecognizing {
    private static let languages = ["id-ID", "en-US"].map(Locale.Language.init(identifier:))

    /// Creates the recognizer.
    public init() {}

    /// Returns the image's text from top to bottom, one string per visual row.
    public func rows(in image: Data) async throws -> [String] {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = Self.languages
        // Correction changes store names and doesn't repair misread digits.
        request.usesLanguageCorrection = false

        let observations = try await request.perform(on: image)
        let fragments = ReceiptStraightening.fragments(from: observations.compactMap(Self.quad))
        return ReceiptRowGrouping.rows(from: fragments)
    }

    private static func quad(from observation: RecognizedTextObservation) -> TextQuad? {
        guard let candidate = observation.topCandidates(1).first else { return nil }
        return TextQuad(
            text: candidate.string,
            topLeft: observation.topLeft.cgPoint,
            topRight: observation.topRight.cgPoint,
            bottomLeft: observation.bottomLeft.cgPoint,
            bottomRight: observation.bottomRight.cgPoint
        )
    }
}
