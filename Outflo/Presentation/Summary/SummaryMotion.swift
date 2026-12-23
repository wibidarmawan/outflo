//
//  SummaryMotion.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import SwiftUI

/// Every animation on Summary, each with its Reduce Motion form: a short fade.
enum SummaryMotion {
    // MARK: - Constants

    private static let sweepStep: TimeInterval = 0.02
    private static let removedScale: CGFloat = 0.96
    /// The part of the whole growth one bar takes; the rest staggers the bars from the first day to the last.
    private static let barGrowthShare = 0.6
    private static let fade = Animation.easeInOut(duration: 0.2)

    // MARK: - Animations

    /// The outline and the amounts of the Expenses and Income tabs when the kind switches.
    static func tabSlide(reduceMotion: Bool) -> Animation {
        reduceMotion ? fade : .snappy(duration: 0.34)
    }

    /// A calendar cell's color change when the kind switches: a diagonal sweep from the side of the tapped tab.
    static func kindSweep(row: Int, column: Int, kind: CategoryKind, reduceMotion: Bool) -> Animation {
        guard !reduceMotion else {
            return fade
        }
        return .snappy(duration: 0.32).delay(sweepStep * Double(sweepOrder(row: row, column: column, kind: kind)))
    }

    /// A cell's turn in the sweep to `kind`: from the top left for expenses, from the top right for income.
    static func sweepOrder(row: Int, column: Int, kind: CategoryKind) -> Int {
        switch kind {
        case .expense: row + column
        case .income: row + MonthGrid.columnCount - 1 - column
        }
    }

    /// The panel's change of view, for the mode and the kind.
    static func modeSwitch(reduceMotion: Bool) -> Animation {
        reduceMotion ? fade : .smooth(duration: 0.48)
    }

    /// The owner's step to another month.
    static func monthStep(reduceMotion: Bool) -> Animation {
        reduceMotion ? fade : .smooth(duration: 0.38)
    }

    /// Returns how much of its height the bar of a day has at `progress`, from 0 to 1; earlier days are ahead.
    static func barGrowth(dayIndex: Int, dayCount: Int, progress: Double) -> Double {
        guard progress < 1 else {
            return 1
        }
        let position = dayCount > 1 ? Double(dayIndex) / Double(dayCount - 1) : 0
        let start = position * (1 - barGrowthShare)
        return min(max((progress - start) / barGrowthShare, 0), 1)
    }

    // MARK: - Transitions

    /// The old view fades and shrinks a little while the new one fades in and draws its chart.
    static func panelTransition(reduceMotion: Bool) -> AnyTransition {
        guard !reduceMotion else {
            return .opacity
        }
        return .asymmetric(
            insertion: .opacity.combined(with: .modifier(active: ChartReveal(progress: 0), identity: ChartReveal(progress: 1))),
            removal: .opacity.combined(with: .scale(scale: removedScale))
        )
    }

    /// How a pushed list opens and closes: a zoom from the calendar day `day`, or the system push when it is nil.
    static func listOpening(from day: Date?, in namespace: Namespace.ID, reduceMotion: Bool) -> AnyNavigationTransition {
        guard let day else {
            return AnyNavigationTransition(.automatic)
        }
        return reduceMotion
            ? AnyNavigationTransition(.crossFade)
            : AnyNavigationTransition(.zoom(sourceID: day, in: namespace))
    }

    /// Digits that change roll into place.
    static func changingNumber(reduceMotion: Bool) -> ContentTransition {
        reduceMotion ? .opacity : .numericText()
    }
}

// MARK: - Chart reveal

extension EnvironmentValues {
    /// How much of a chart is drawn, from 0 to 1; below 1 only while its view is appearing.
    @Entry var chartProgress: Double = 1
}

/// Animates `chartProgress` for the charts inside, because Swift Charts can't turn one chart into another.
private struct ChartReveal: ViewModifier, Animatable {
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content.environment(\.chartProgress, progress)
    }
}

/// A pie from the top, clockwise; as a mask it reveals the donut.
nonisolated struct DonutSweep: Shape {
    private static let top = Angle.degrees(-90)
    private static let fullTurn = 360.0

    /// The share of the circle covered, from 0 to 1.
    let progress: Double

    func path(in rect: CGRect) -> Path {
        guard progress < 1 else {
            return Path(rect)
        }
        let center = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()
        path.move(to: center)
        path.addArc(
            center: center,
            radius: max(rect.width, rect.height),
            startAngle: Self.top,
            endAngle: Self.top + .degrees(Self.fullTurn * max(progress, 0)),
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

// MARK: - Month step

/// Remembers the owner's last month step until its data is on screen, so a month that changes on its own doesn't animate.
/// A class, because the outgoing calendar must read the newest direction while it leaves.
@MainActor
final class MonthStep {
    private(set) var isPending = false
    private(set) var isForward = false
    private var lastID = 0

    /// Call when the owner taps ‹ or ›.
    /// - Returns: the step's id, for `finish(_:)`.
    func begin(forward: Bool) -> Int {
        isPending = true
        isForward = forward
        lastID += 1
        return lastID
    }

    /// Call once the month is on screen.
    func finish() {
        isPending = false
    }

    /// Ends step `id` when it changed nothing on screen; does nothing if the owner has stepped again since.
    func finish(_ id: Int) {
        guard id == lastID else {
            return
        }
        finish()
    }
}

/// Slides the calendar, or a whole month to and from an empty one, in the direction of time while it fades;
/// only fades under Reduce Motion.
struct MonthSlide: Transition {
    let step: MonthStep
    let distance: CGFloat
    let reduceMotion: Bool

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .offset(x: reduceMotion ? 0 : offset(for: phase))
            .opacity(phase.isIdentity ? 1 : 0)
    }

    /// The new month comes from the side of its time and the old one leaves the other way.
    private func offset(for phase: TransitionPhase) -> CGFloat {
        let incomingSide = step.isForward ? distance : -distance
        switch phase {
        case .willAppear: return incomingSide
        case .identity: return 0
        case .didDisappear: return -incomingSide
        }
    }
}
