//
//  SummaryView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// A list opened from a calendar day, slice, bar or row on Summary.
struct TransactionListRoute: Hashable {
    let scope: TransactionScope
    /// The category name or the day, in the language chosen when it was opened.
    let title: String
    /// The calendar day the list zooms out of; nil for a slice, bar or row, which use the system push.
    let zoomSource: Date?
    /// Whether a day has several categories. Its filter button must be there from the start, or iOS adds it only after the opening animation.
    let expectsFilter: Bool
}

/// A screen pushed onto Summary.
enum SummaryRoute: Hashable {
    case transactions(TransactionListRoute), review
}

/// The Summary tab: the month with its net and ‹ ›, the row that opens Review, the expenses/income tabs, the spending
/// calendar, the Categories/Daily panel and a floating + button.
struct SummaryView: View {
    // MARK: - Constants

    private static let loadingHeight: CGFloat = 220
    private static let screenMargin: CGFloat = 20
    private static let sectionSpacing: CGFloat = 16
    private static let cardInset: CGFloat = 16
    private static let headerTopInset: CGFloat = 4
    private static let cardTextSpacing: CGFloat = 6
    private static let storeFailedIllustrationWidth: CGFloat = 190
    /// The + symbol with its room; the button style adds its own padding around it.
    private static let addSymbolSize: CGFloat = 40
    private static let addButtonBottomGap: CGFloat = 12
    /// The button keeps its size at larger text sizes, like the tab bar below it.
    private static let addButtonMaximumTypeSize = DynamicTypeSize.large
    /// The calendar has a fixed height, so its text stops growing here.
    private static let calendarMaximumTypeSize = DynamicTypeSize.xxxLarge

    // MARK: - Properties

    @State private var viewModel: SummaryViewModel
    @State private var path: [SummaryRoute] = []
    /// The height of the status bar, without the navigation bar that `NavigationStack` adds.
    @State private var statusBarHeight: CGFloat = 0
    /// The counts in the row that opens Review; held while Review is open.
    @State private var shownReviewCounts = ReviewCounts()
    @State private var addFormViewModel: TransactionFormViewModel?
    @State private var scanViewModel: ReceiptScanViewModel
    /// The camera or photo picker opened from the + menu.
    @State private var receiptSource: ReceiptSource?
    @State private var monthStep = MonthStep()
    /// How far a whole month slides when the other month has nothing to show.
    @State private var screenWidth: CGFloat = 0
    /// Links a calendar day with the list that zooms out of it.
    @Namespace private var dayZoom
    private let reviewCounts: ReviewCounts
    private let makeTransactionsViewModel: @MainActor (TransactionScope, Bool) -> CategoryTransactionsViewModel
    private let makeFormViewModel: @MainActor (TransactionFormViewModel.Mode) -> TransactionFormViewModel
    private let makeReviewView: @MainActor () -> ReviewView
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Creates the Summary tab.
    /// - Parameters:
    ///   - scanViewModel: reads the receipts scanned from the + menu.
    ///   - reviewCounts: what waits in the Review queue now.
    ///   - makeTransactionsViewModel: builds the ViewModel of a pushed transaction list, from its scope and whether it expects a filter.
    ///   - makeFormViewModel: builds the ViewModel of the "+" sheet and of a drill-in row's edit sheet.
    ///   - makeReviewView: builds the Review screen its row opens.
    init(
        viewModel: SummaryViewModel,
        scanViewModel: ReceiptScanViewModel,
        reviewCounts: ReviewCounts,
        makeTransactionsViewModel: @escaping @MainActor (TransactionScope, Bool) -> CategoryTransactionsViewModel,
        makeFormViewModel: @escaping @MainActor (TransactionFormViewModel.Mode) -> TransactionFormViewModel,
        makeReviewView: @escaping @MainActor () -> ReviewView
    ) {
        _viewModel = State(initialValue: viewModel)
        _scanViewModel = State(initialValue: scanViewModel)
        self.reviewCounts = reviewCounts
        self.makeTransactionsViewModel = makeTransactionsViewModel
        self.makeFormViewModel = makeFormViewModel
        self.makeReviewView = makeReviewView
    }

    // MARK: - Body

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: Self.sectionSpacing) {
                    header
                        .animation(monthAnimation, value: shownMonth)
                    reviewEntry
                        .animation(monthAnimation, value: shownMonth)
                    VStack(spacing: Self.sectionSpacing) {
                        storeFailedCard
                        content
                    }
                    .animation(monthAnimation, value: shownMonth)
                    // Under Reduce Motion only the row fades; what is below it takes its new place at once.
                    .transaction(value: shownReviewCounts) { transaction in
                        if reduceMotion {
                            transaction.animation = nil
                        }
                    }
                }
            }
            .groundBackground()
            .overlay {
                emptyMonthOverlay
                    .padding(.top, statusBarHeight)
                    .animation(monthAnimation, value: shownMonth)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { screenWidth = $0 }
            // The navigation bar stays, empty, and the content starts under it: a hidden one got lost when a drag back was cancelled.
            .contentMargins(.top, statusBarHeight)
            // The bar's blur would cover the header.
            .scrollEdgeEffectHidden(true, for: .top)
            .overlay(alignment: .top) {
                Color(.ground)
                    .frame(height: statusBarHeight)
                    .allowsHitTesting(false)
            }
            .ignoresSafeArea(.container, edges: .top)
            .onChange(of: shownMonth) { _, shown in
                // A month that loads after another tap leaves the newer step pending.
                if shown == nil || shown == viewModel.month {
                    monthStep.finish()
                }
            }
            .sensoryFeedback(.selection, trigger: viewModel.summaryKind)
            .sensoryFeedback(.selection, trigger: viewModel.chartMode)
            // An inset, so the last row can still scroll clear of the button.
            .safeAreaInset(edge: .bottom, alignment: .trailing, spacing: 0) {
                addButton
            }
            .tabBarStaysWithRoot(isScreenOpen: !path.isEmpty)
            // Still names this screen for the back button of the lists it opens.
            .navigationTitle(monthTitle)
            // Inline: a large title takes its room even without its text, and pulling down then ends in a jump.
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(removing: .title)
            .navigationDestination(for: SummaryRoute.self) { route in
                destination(for: route)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { statusBarHeight = $0 }
        .reviewEntryUpdates(
            shown: $shownReviewCounts,
            latest: reviewCounts,
            isReviewOpen: path.contains(.review),
            animation: ReviewEntryMotion.returning(reduceMotion: reduceMotion)
        )
        .environment(\.hidesAmounts, viewModel.hidesAmounts)
        .sheet(item: $addFormViewModel) { formViewModel in
            TransactionFormView(viewModel: formViewModel)
                .limitedTextSize()
        }
        .receiptScan(source: $receiptSource, viewModel: scanViewModel) { draft in
            addFormViewModel = makeFormViewModel(.scan(draft))
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else {
                return
            }
            await viewModel.refresh()
        }
        .task {
            await viewModel.observeStoreChanges()
        }
    }

    // MARK: - Header

    private var header: some View {
        SummaryHeader(
            title: monthTitle,
            net: loadedSummary?.net,
            toggleAmounts: viewModel.toggleAmountVisibility,
            canGoToNextMonth: viewModel.canGoToNextMonth,
            previousMonth: { await stepMonth(forward: false, load: viewModel.previousMonth) },
            nextMonth: { await stepMonth(forward: true, load: viewModel.nextMonth) }
        )
        .padding(.horizontal, Self.screenMargin)
        .padding(.top, Self.headerTopInset)
    }

    private var monthTitle: String {
        MonthTitle.string(viewModel.month, language: AppLanguage(locale: locale))
    }

    // MARK: - Add button

    /// Floats above the tab bar. Attached to the root screen only, so pushed lists don't show it.
    private var addButton: some View {
        addMenu
            .padding(.trailing, Self.screenMargin)
            .padding(.bottom, Self.addButtonBottomGap)
    }

    /// The ways to add a transaction by hand.
    private var addMenu: some View {
        Menu {
            Button("add.manual", systemImage: "square.and.pencil") {
                addFormViewModel = makeFormViewModel(.add)
            }
            Menu("add.scan", systemImage: "doc.text.viewfinder") {
                if DocumentCameraView.isAvailable {
                    Button("add.scan.camera", systemImage: "camera") {
                        receiptSource = .camera
                    }
                }
                Button("add.scan.photos", systemImage: "photo.on.rectangle") {
                    receiptSource = .photos
                }
            }
            Button("add.transfer", systemImage: "arrow.left.arrow.right") {
                addFormViewModel = makeFormViewModel(.addTransfer)
            }
        } label: {
            Label("summary.add", systemImage: "plus")
                .labelStyle(.iconOnly)
                .font(.title2.weight(.semibold))
                .foregroundStyle(Color(.ground))
                .frame(width: Self.addSymbolSize, height: Self.addSymbolSize)
        }
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.circle)
        .dynamicTypeSize(...Self.addButtonMaximumTypeSize)
    }

    // MARK: - Sections

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: Self.loadingHeight)
        case .emptyMonth:
            // Drawn by `emptyMonthOverlay`, centered on the screen like the other tabs' empty states.
            EmptyView()
        case .loaded(let summary):
            VStack(spacing: Self.sectionSpacing) {
                SummaryFigures(summary: summary, selectedKind: viewModel.summaryKind, onSelect: selectKind)
                SpendingCalendar(summary: summary, monthStep: monthStep, zoomNamespace: dayZoom) { day in
                    path.append(.transactions(route(forDay: day, in: summary, zoomSource: day)))
                }
                .dynamicTypeSize(...Self.calendarMaximumTypeSize)
                .padding(.horizontal, Self.screenMargin)
                SummaryPanel(
                    summary: summary,
                    mode: chartModeBinding,
                    onSelectCategory: { path.append(.transactions(route(for: $0, in: summary))) },
                    onSelectDay: { path.append(.transactions(route(forDay: $0, in: summary))) }
                )
            }
            // Runs only to and from an empty month; between two loaded months just the calendar slides.
            .transition(monthSlide)
        }
    }

    /// Opens Review; there is no row while nothing is pending. Outside `content`, so a loading or empty month shows it too.
    @ViewBuilder
    private var reviewEntry: some View {
        if let entry = ReviewEntry(shownReviewCounts) {
            Button {
                path.append(.review)
            } label: {
                ReviewEntryRow(entry: entry)
                    .padding(Self.cardInset)
                    .background(Color(.surface), in: .rect(cornerRadius: SurfaceRadius.card, style: .continuous))
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, Self.screenMargin)
            .transition(.opacity)
        }
    }

    /// Hidden while the store is closed: the month may have spending that can't be read.
    private var emptyMonthOverlay: some View {
        ZStack {
            if case .emptyMonth(let month) = viewModel.state, !viewModel.storeFailed {
                ContentUnavailableView {
                    Label {
                        SummaryEmptyText(kind: viewModel.summaryKind, month: month)
                            .contentTransition(.opacity)
                    } icon: {
                        EmptyStateIllustration(.illustrationMonthEmpty)
                    }
                }
                // Between two empty months the drawing stays and only the month's name fades over.
                .transition(monthSlide)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // It covers the header, whose ‹ › must stay tappable.
        .allowsHitTesting(false)
    }

    /// Moves a whole month across the screen in the direction of time.
    private var monthSlide: MonthSlide {
        MonthSlide(step: monthStep, distance: screenWidth, reduceMotion: reduceMotion)
    }

    /// Records only last until the app closes; said here too, since Settings is easy to miss.
    @ViewBuilder
    private var storeFailedCard: some View {
        if viewModel.storeFailed {
            card {
                VStack(spacing: Self.cardInset) {
                    EmptyStateIllustration(.illustrationDataError, width: Self.storeFailedIllustrationWidth)
                    VStack(spacing: Self.cardTextSpacing) {
                        Text("summary.storeFailed.title")
                            .font(.headline)
                        Text("settings.status.storeFailed")
                            .font(.subheadline)
                            .foregroundStyle(Color(.inkSecondary))
                    }
                    .multilineTextAlignment(.center)
                    .accessibilityElement(children: .combine)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    /// A `Surface` card as wide as the screen's content.
    private func card(@ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Self.cardInset) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Self.cardInset)
        .background(Color(.surface), in: .rect(cornerRadius: SurfaceRadius.card, style: .continuous))
        .padding(.horizontal, Self.screenMargin)
    }

    // MARK: - Actions

    /// Shows `kind`; tapping the chosen figure again does nothing, like a segmented control.
    private func selectKind(_ kind: CategoryKind) {
        guard kind != viewModel.summaryKind else {
            return
        }
        withAnimation(switchAnimation) {
            viewModel.setSummaryKind(kind)
        }
    }

    /// Loads another month and animates to it. A step that leaves the same month on screen, such as after a failed
    /// load, ends here, so a later change on its own doesn't animate.
    private func stepMonth(forward: Bool, load: @MainActor () async -> Void) async {
        let monthBefore = shownMonth
        let stepID = monthStep.begin(forward: forward)
        await load()
        if shownMonth == monthBefore {
            monthStep.finish(stepID)
        }
    }

    /// Shared by the kind and chart-mode switches; a plain ease under Reduce Motion.
    private var switchAnimation: Animation {
        SummaryMotion.modeSwitch(reduceMotion: reduceMotion)
    }

    /// Only for a month the owner stepped to; one that changes on its own doesn't animate.
    private var monthAnimation: Animation? {
        monthStep.isPending ? SummaryMotion.monthStep(reduceMotion: reduceMotion) : nil
    }

    /// The numbers on screen; nil while loading or when the month has none.
    private var loadedSummary: MonthlySummary? {
        guard case .loaded(let summary) = viewModel.state else {
            return nil
        }
        return summary
    }

    /// The month whose numbers or empty state are on screen; nil while loading.
    private var shownMonth: Date? {
        switch viewModel.state {
        case .loading: nil
        case .emptyMonth(let month): month
        case .loaded(let summary): summary.monthStart
        }
    }

    // MARK: - Bindings

    private var chartModeBinding: Binding<SummaryChartMode> {
        Binding(
            get: { viewModel.chartMode },
            set: { mode in
                withAnimation(switchAnimation) {
                    viewModel.setChartMode(mode)
                }
            }
        )
    }

    // MARK: - Routes

    /// The screen `route` opens. Only a calendar day zooms; Review uses the system push.
    @ViewBuilder
    private func destination(for route: SummaryRoute) -> some View {
        switch route {
        case .transactions(let list):
            CategoryTransactionsView(
                viewModel: makeTransactionsViewModel(list.scope, list.expectsFilter),
                title: list.title,
                scope: list.scope,
                makeFormViewModel: makeFormViewModel
            )
            .navigationTransition(
                SummaryMotion.listOpening(from: list.zoomSource, in: dayZoom, reduceMotion: reduceMotion)
            )
        case .review:
            makeReviewView()
        }
    }

    private func route(for item: CategoryTotal, in summary: MonthlySummary) -> TransactionListRoute {
        TransactionListRoute(
            scope: .category(id: item.category?.id, monthStart: summary.monthStart, kind: summary.kind),
            title: CategoryDisplayName.name(for: item.category, language: AppLanguage(locale: locale)),
            zoomSource: nil,
            expectsFilter: false
        )
    }

    private func route(forDay day: Date, in summary: MonthlySummary, zoomSource: Date? = nil) -> TransactionListRoute {
        let categoryCount = summary.days.first { $0.date == day }?.byCategory.count ?? 0
        return TransactionListRoute(
            scope: .day(day, kind: summary.kind),
            title: day.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(locale)),
            zoomSource: zoomSource,
            expectsFilter: categoryCount > 1
        )
    }
}
