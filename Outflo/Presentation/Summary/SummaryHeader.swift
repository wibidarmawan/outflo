//
//  SummaryHeader.swift
//  Outflo
//
//  Created by Wibi Darmawan on 23/12/26.
//

import SwiftUI

/// Summary's first line: the month and ‹ ›. It is content, not a toolbar, so it scrolls away.
struct SummaryHeader: View {
    // MARK: - Constants

    private static let buttonSize: CGFloat = 44
    private static let spacing: CGFloat = 12
    /// The controls keep their size at larger text sizes, like toolbar buttons.
    private static let controlsMaximumTypeSize = DynamicTypeSize.large

    // MARK: - Properties

    /// The month as text, such as "December 2026".
    let title: String
    let canGoToNextMonth: Bool
    let previousMonth: @MainActor () async -> Void
    let nextMonth: @MainActor () async -> Void

    // MARK: - Body

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Self.spacing) {
                titleText
                    .lineLimit(1)
                Spacer(minLength: 0)
                controls
            }
            // A large title takes its own line instead of being cut.
            VStack(alignment: .leading, spacing: Self.spacing) {
                titleText
                    .fixedSize(horizontal: false, vertical: true)
                controls
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Subviews

    private var titleText: some View {
        Text(verbatim: title)
            .font(.title2.bold())
            .foregroundStyle(Color(.ink))
            .accessibilityAddTraits(.isHeader)
    }

    private var controls: some View {
        HStack(spacing: 0) {
            stepButton("summary.previousMonth", systemImage: "chevron.left", action: previousMonth)
            stepButton("summary.nextMonth", systemImage: "chevron.right", action: nextMonth)
                .disabled(!canGoToNextMonth)
        }
        .glassEffect(.regular.interactive(), in: .capsule)
        .dynamicTypeSize(...Self.controlsMaximumTypeSize)
    }

    private func stepButton(
        _ titleKey: LocalizedStringKey,
        systemImage: String,
        action: @escaping @MainActor () async -> Void
    ) -> some View {
        Button {
            Task { await action() }
        } label: {
            Label(titleKey, systemImage: systemImage)
                .labelStyle(.iconOnly)
                .font(.body.weight(.medium))
                .frame(width: Self.buttonSize, height: Self.buttonSize)
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .tint(Color(.ink))
    }
}
