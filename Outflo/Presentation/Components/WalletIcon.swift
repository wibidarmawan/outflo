//
//  WalletIcon.swift
//  Outflo
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Domain
import SwiftUI

/// A wallet's SF Symbol in a continuous rounded square of its color, the same chip as `CategoryIcon`.
struct WalletIcon: View {
    // MARK: - Constants

    private static let cornerRatio: CGFloat = 0.32
    private static let glyphRatio: CGFloat = 0.5
    private static let missingSymbol = "questionmark"

    // MARK: - Properties

    private let wallet: Wallet?
    private let colorKey: CategoryColorKey?
    private let symbolName: String
    /// True for a preset's chip, which always sits next to its name and has no wallet to name.
    private let isDecorative: Bool
    private let baseSize: CGFloat
    @ScaledMetric private var scale: CGFloat = 1
    @Environment(\.locale) private var locale

    /// Creates an icon chip.
    /// - Parameters:
    ///   - wallet: the wallet; nil draws a gray question mark.
    ///   - size: the side length at the default text size; it scales with Dynamic Type.
    init(wallet: Wallet?, size: CGFloat = 28) {
        self.wallet = wallet
        colorKey = wallet?.colorKey
        symbolName = wallet?.symbolName ?? Self.missingSymbol
        isDecorative = false
        baseSize = size
    }

    /// Creates the chip of a wallet not stored yet, such as a preset; VoiceOver skips it.
    /// - Parameters:
    ///   - colorKey: the chip color.
    ///   - symbolName: the SF Symbol.
    ///   - size: the side length at the default text size; it scales with Dynamic Type.
    init(colorKey: CategoryColorKey, symbolName: String, size: CGFloat = 28) {
        wallet = nil
        self.colorKey = colorKey
        self.symbolName = symbolName
        isDecorative = true
        baseSize = size
    }

    // MARK: - Body

    var body: some View {
        let side = baseSize * scale
        Image(systemName: symbolName)
            .font(.system(size: side * Self.glyphRatio, weight: .semibold))
            .foregroundStyle(Color(.glyphInk))
            .frame(width: side, height: side)
            .background(CategoryStyle.color(colorKey), in: .rect(cornerRadius: side * Self.cornerRatio, style: .continuous))
            .accessibilityElement()
            .accessibilityLabel(WalletDisplayName.name(for: wallet, language: AppLanguage(locale: locale)))
            .accessibilityHidden(isDecorative)
    }
}
