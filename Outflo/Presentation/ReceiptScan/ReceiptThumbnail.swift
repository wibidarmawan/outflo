//
//  ReceiptThumbnail.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import CoreGraphics
import Foundation
import ImageIO
import SwiftUI

/// The receipt's image above the form; a tap switches between fitted and full width, so small print can be read.
struct ReceiptThumbnail: View {
    // MARK: - Constants

    private static let fittedHeight: CGFloat = 180
    private static let cornerRadius: CGFloat = 8
    private static let borderWidth: CGFloat = 0.5
    /// Enough to keep a long receipt sharp at full width.
    nonisolated private static let maximumPixelSize = 2400

    // MARK: - Properties

    /// The encoded image.
    let imageData: Data
    @State private var image: CGImage?
    @State private var isDecoding = true
    @State private var isExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Creates the thumbnail.
    init(imageData: Data) {
        self.imageData = imageData
    }

    // MARK: - Body

    var body: some View {
        // A ZStack instead of a Group, which would start the task again when its content changes.
        ZStack {
            if let image {
                toggleButton(for: image)
            } else if isDecoding {
                Color.clear
                    .frame(height: Self.fittedHeight)
            }
        }
        .task {
            image = await Self.decodedImage(from: imageData)
            isDecoding = false
        }
    }

    // MARK: - Subviews

    private func toggleButton(for image: CGImage) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : .snappy) {
                isExpanded.toggle()
            }
        } label: {
            Image(decorative: image, scale: 1)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .clipShape(.rect(cornerRadius: Self.cornerRadius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
                        .strokeBorder(.separator, lineWidth: Self.borderWidth)
                }
                .frame(maxWidth: .infinity, maxHeight: isExpanded ? nil : Self.fittedHeight)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("form.scan.imageLabel"))
        .accessibilityValue(Text(isExpanded ? "form.scan.imageExpanded" : "form.scan.imageFitted"))
    }

    // MARK: - Decoding

    /// Decodes a screen-sized version away from the main actor, turned upright. Returns nil when the data isn't an image.
    @concurrent
    nonisolated private static func decodedImage(from data: Data) async -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maximumPixelSize,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
