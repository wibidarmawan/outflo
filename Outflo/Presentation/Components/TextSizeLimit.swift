//
//  TextSizeLimit.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import SwiftUI

/// The largest text the app shows: the iPhone's default size. Smaller sizes still follow the iPhone.
private let maximumTypeSize = DynamicTypeSize.large

extension View {
    /// Stops text from growing past the iPhone's default size.
    /// Apply it to the content of every sheet and cover too: they don't inherit it from the screen that opens them.
    func limitedTextSize() -> some View {
        dynamicTypeSize(...maximumTypeSize)
    }
}
