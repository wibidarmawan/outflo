//
//  EmptyStateIllustration.swift
//  Outflo
//
//  Created by Wibi Darmawan on 23/12/26.
//

import SwiftUI

/// The drawing above the text of an empty state or a failure: decorative, so VoiceOver skips it.
struct EmptyStateIllustration: View {
    // MARK: - Constants

    static let defaultWidth: CGFloat = 220
    /// Leaves room for the text at accessibility sizes.
    private static let compactWidth: CGFloat = 130

    // MARK: - Properties

    private let image: ImageResource
    private let width: CGFloat
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the illustration.
    /// - Parameters:
    ///   - image: an asset from the Illustrations folder, with a Light and a Dark version.
    ///   - width: its width below the accessibility sizes.
    init(_ image: ImageResource, width: CGFloat = defaultWidth) {
        self.image = image
        self.width = width
    }

    // MARK: - Body

    var body: some View {
        Image(image)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: dynamicTypeSize.isAccessibilitySize ? Self.compactWidth : width)
            .accessibilityHidden(true)
    }
}
