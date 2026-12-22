//
//  ReceiptTextRecognizing.swift
//  Domain
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation

/// Reads the text of a receipt photo or payment screenshot.
public protocol ReceiptTextRecognizing: Sendable {
    /// Returns the image's text from top to bottom, one string per visual row.
    /// - Parameter image: Encoded image data, such as JPEG, HEIC or PNG.
    func rows(in image: Data) async throws -> [String]
}
