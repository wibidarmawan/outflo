//
//  ReviewEntryRow.swift
//  Outflo
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import SwiftUI

/// What the row that opens Review says.
enum ReviewEntry: Equatable {
    /// Transactions to review; possible promos aren't counted.
    case waiting(Int)
    /// Only possible promos are left.
    case promos(Int)

    /// Creates the entry for `counts`; nil when nothing is pending, so no row shows.
    init?(_ counts: ReviewCounts) {
        if counts.waiting > 0 {
            self = .waiting(counts.waiting)
        } else if counts.promos > 0 {
            self = .promos(counts.promos)
        } else {
            return nil
        }
    }
}

/// The label of the row that opens Review, on Summary and Transactions. The screen adds the button and the card.
struct ReviewEntryRow: View {
    // MARK: - Constants

    private static let spacing: CGFloat = 10

    // MARK: - Properties

    /// What waits.
    let entry: ReviewEntry
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Body

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Self.spacing) {
            Image(systemName: "checkmark.circle")
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.accentColor)
                .accessibilityHidden(true)
            Text(titleKey)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color(.ink))
                .multilineTextAlignment(.leading)
                .contentTransition(SummaryMotion.changingNumber(reduceMotion: reduceMotion))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color(.inkSecondary))
                .accessibilityHidden(true)
        }
    }

    // MARK: - Text

    /// One `Text` for both cases, so its number can roll.
    private var titleKey: LocalizedStringKey {
        switch entry {
        case .waiting(let count): "review.entry.waiting \(count)"
        case .promos(let count): "review.entry.promos \(count)"
        }
    }
}

// MARK: - Motion

/// How the row changes when the owner comes back from Review.
enum ReviewEntryMotion {
    private static let duration: TimeInterval = 0.34
    /// Lets the pop uncover the row before it changes.
    private static let uncoverDelay: TimeInterval = 0.1
    private static let fadeDuration: TimeInterval = 0.2

    /// The number rolling, or the row fading out while the content below moves up; a short fade under Reduce Motion.
    static func returning(reduceMotion: Bool) -> Animation {
        reduceMotion
            ? .easeInOut(duration: fadeDuration)
            : .snappy(duration: duration).delay(uncoverDelay)
    }
}

extension View {
    /// Keeps `shown` in step with `latest`, but holds it while Review is open and then changes it once, animated.
    /// - Parameters:
    ///   - shown: the counts on screen.
    ///   - latest: the counts loaded last; changes while Review is closed show at once, without motion.
    ///   - isReviewOpen: whether this screen has Review open.
    ///   - animation: used when Review closes; nil shows the change at once.
    func reviewEntryUpdates(
        shown: Binding<ReviewCounts>,
        latest: ReviewCounts,
        isReviewOpen: Bool,
        animation: Animation?
    ) -> some View {
        modifier(ReviewEntryUpdates(shown: shown, latest: latest, isReviewOpen: isReviewOpen, animation: animation))
    }
}

/// See `reviewEntryUpdates(shown:latest:isReviewOpen:animation:)`.
private struct ReviewEntryUpdates: ViewModifier {
    @Binding var shown: ReviewCounts
    let latest: ReviewCounts
    let isReviewOpen: Bool
    let animation: Animation?

    func body(content: Content) -> some View {
        content
            .onChange(of: latest, initial: true) {
                guard !isReviewOpen else {
                    return
                }
                shown = latest
            }
            .onChange(of: isReviewOpen) {
                guard !isReviewOpen else {
                    return
                }
                withAnimation(animation) {
                    shown = latest
                }
            }
    }
}
