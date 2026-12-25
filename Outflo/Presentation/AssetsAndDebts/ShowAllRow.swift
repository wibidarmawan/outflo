//
//  ShowAllRow.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import SwiftUI

/// Opens and closes the rest of a long list in place: "Show All (8)" or "Show Less".
struct ShowAllRow: View {
    // MARK: - Constants

    private static let spacing: CGFloat = 6
    private static let tapSize: CGFloat = 44
    /// The ground row's own insets add the rest of the tap area.
    private static let minimumHeight = tapSize - 2 * GroundRowInset.vertical
    private static let openAngle = Angle.degrees(180)

    // MARK: - Properties

    /// Every card of the list, hidden or not.
    let count: Int
    @Binding var isExpanded: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Body

    var body: some View {
        Button {
            withAnimation(AssetsAndDebtsMotion.listChange(reduceMotion: reduceMotion)) {
                isExpanded.toggle()
            }
        } label: {
            HStack(spacing: Self.spacing) {
                title
                Image(systemName: "chevron.down")
                    .imageScale(.small)
                    .rotationEffect(isExpanded ? Self.openAngle : .zero)
                    .accessibilityHidden(true)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.accentColor)
            .frame(maxWidth: .infinity, minHeight: Self.minimumHeight, alignment: .leading)
            .contentShape(.rect)
        }
    }

    // MARK: - Subviews

    @ViewBuilder
    private var title: some View {
        if isExpanded {
            Text("assets.showLess")
        } else {
            Text("assets.showAll \(count)")
                .contentTransition(SummaryMotion.changingNumber(reduceMotion: reduceMotion))
        }
    }
}
