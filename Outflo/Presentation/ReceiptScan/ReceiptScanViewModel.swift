//
//  ReceiptScanViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import Foundation
import ImageIO
import Observation

/// Where a receipt's image comes from.
enum ReceiptSource {
    case camera, photos
}

/// Turns captured images into a draft for the transaction form. Keeps no image after reading.
@Observable
@MainActor
final class ReceiptScanViewModel {
    // MARK: - State

    /// True while the text is being read.
    private(set) var isReading = false
    /// True while a picked photo is being loaded, before it can be read.
    var isLoadingPhoto = false
    /// True from picking a photo until its text is read; the whole screen is blocked meanwhile.
    var isBusy: Bool { isLoadingPhoto || isReading }
    /// True when the image couldn't be opened, until the owner closes the alert.
    var hasImageError = false

    @ObservationIgnored private let readReceipt: ReadReceipt

    // MARK: - Init

    /// Creates the ViewModel.
    init(readReceipt: ReadReceipt) {
        self.readReceipt = readReceipt
    }

    // MARK: - Actions

    /// Reads the pages of one receipt. A receipt without readable text still gives a draft, so the form can open.
    /// - Returns: The draft, or nil when there are no pages, the first isn't an image, or another read is running.
    func read(_ images: [Data]) async -> ReceiptDraft? {
        guard !isReading, let firstPage = images.first else {
            return nil
        }
        guard Self.isImage(firstPage) else {
            hasImageError = true
            return nil
        }
        isReading = true
        defer { isReading = false }
        return ReceiptDraft(suggestion: await readReceipt(images: images), imageData: firstPage)
    }

    // MARK: - Helpers

    private static func isImage(_ data: Data) -> Bool {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return false
        }
        return CGImageSourceCopyPropertiesAtIndex(source, 0, nil) != nil
    }
}
