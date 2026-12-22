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
}

/// The Summary tab: the month in the toolbar, expenses/income/net, the spending calendar, the
/// Categories/Daily panel and the "to review" banner.
struct SummaryView: View {
    // MARK: - Constants

    private static let loadingHeight: CGFloat = 220
    private static let screenMargin: CGFloat = 20
    private static let sectionSpacing: CGFloat = 16
    private static let cardInset: CGFloat = 16
    /// The calendar has a fixed height, so its text stops growing here.
    private static let calendarMaximumTypeSize = DynamicTypeSize.xxxLarge

    // MARK: - Properties

    @State private var viewModel: SummaryViewModel
    @State private var path: [TransactionListRoute] = []
    @State private var addFormViewModel: TransactionFormViewModel?
    @State private var isShowingShortcutSetup = false
    @State private var scanViewModel: ReceiptScanViewModel
    /// The camera or photo picker opened from the + menu.
    @State private var receiptSource: ReceiptSource?
    @State private var monthStep = MonthStep()
    /// Links a calendar day with the list that zooms out of it.
    @Namespace private var dayZoom
    private let makeTransactionsViewModel: @MainActor (TransactionScope) -> CategoryTransactionsViewModel
    private let makeFormViewModel: @MainActor (TransactionFormViewModel.Mode) -> TransactionFormViewModel
    private let openReview: @MainActor () -> Void
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Creates the Summary tab.
    /// - Parameters:
    ///   - scanViewModel: reads the receipts scanned from the + menu.
    ///   - makeTransactionsViewModel: builds the ViewModel of a pushed transaction list.
    ///   - makeFormViewModel: builds the ViewModel of the "+" sheet and of a drill-in row's edit sheet.
    ///   - openReview: switches to the Review tab.
    init(
        viewModel: SummaryViewModel,
        scanViewModel: ReceiptScanViewModel,
        makeTransactionsViewModel: @escaping @MainActor (TransactionScope) -> CategoryTransactionsViewModel,
        makeFormViewModel: @escaping @MainActor (TransactionFormViewModel.Mode) -> TransactionFormViewModel,
        openReview: @escaping @MainActor () -> Void
    ) {
        _viewModel = State(initialValue: viewModel)
        _scanViewModel = State(initialValue: scanViewModel)
        self.makeTransactionsViewModel = makeTransactionsViewModel
        self.makeFormViewModel = makeFormViewModel
        self.openReview = openReview
    }

    // MARK: - Body

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: Self.sectionSpacing) {
                    storeFailedCard
                    content
                }
                .animation(monthStep.isPending ? SummaryMotion.monthStep(reduceMotion: reduceMotion) : nil, value: loadedMonth)
            }
            .groundBackground()
            .onChange(of: loadedMonth) { _, loaded in
                // A month that loads after another tap leaves the newer step pending.
                if loaded == nil || loaded == viewModel.month {
                    monthStep.finish()
                }
            }
            .sensoryFeedback(.selection, trigger: viewModel.summaryKind)
            .sensoryFeedback(.selection, trigger: viewModel.chartMode)
            .safeAreaBar(edge: .bottom) {
                reviewBanner
            }
            .navigationTitle(MonthTitle.string(viewModel.month, language: AppLanguage(locale: locale)))
            .toolbarTitleDisplayMode(.inlineLarge)
            .toolbar {
                MonthToolbar(
                    canGoToNextMonth: viewModel.canGoToNextMonth,
                    previousMonth: { await stepMonth(forward: false, load: viewModel.previousMonth) },
                    nextMonth: { await stepMonth(forward: true, load: viewModel.nextMonth) }
                )
                ToolbarSpacer(.fixed, placement: .topBarTrailing)
                ToolbarItem(placement: .topBarTrailing) {
                    addMenu
                }
            }
            .navigationDestination(for: TransactionListRoute.self) { route in
                CategoryTransactionsView(
                    viewModel: makeTransactionsViewModel(route.scope),
                    title: route.title,
                    scope: route.scope,
                    makeFormViewModel: makeFormViewModel
                )
                .navigationTransition(
                    SummaryMotion.listOpening(from: route.zoomSource, in: dayZoom, reduceMotion: reduceMotion)
                )
            }
        }
        .sheet(item: $addFormViewModel) { formViewModel in
            TransactionFormView(viewModel: formViewModel)
        }
        .sheet(isPresented: $isShowingShortcutSetup) {
            ShortcutSetupSheet()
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

    // MARK: - Add menu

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
                .foregroundStyle(.background)
        }
        .buttonStyle(.glassProminent)
    }

    // MARK: - Sections

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: Self.loadingHeight)
        case .neverReceived:
            guideCard
        case .emptyMonth:
            SummaryEmptyLine(kind: viewModel.summaryKind, month: viewModel.month)
                .padding(.horizontal, Self.screenMargin)
                .padding(.top, Self.sectionSpacing)
        case .loaded(let summary):
            SummaryFigures(summary: summary, selectedKind: viewModel.summaryKind, onSelect: selectKind)
                .padding(.horizontal, Self.screenMargin)
            SpendingCalendar(summary: summary, monthStep: monthStep, zoomNamespace: dayZoom) { day in
                path.append(route(forDay: day, kind: summary.kind, zoomSource: day))
            }
            .dynamicTypeSize(...Self.calendarMaximumTypeSize)
            .padding(.horizontal, Self.screenMargin)
            SummaryPanel(
                summary: summary,
                mode: chartModeBinding,
                onSelectCategory: { path.append(route(for: $0, in: summary)) },
                onSelectDay: { path.append(route(forDay: $0, kind: summary.kind)) }
            )
        }
    }

    /// Records only last until the app closes; said here too, since Settings is easy to miss.
    @ViewBuilder
    private var storeFailedCard: some View {
        if viewModel.storeFailed {
            card {
                NeedsCheckLabel("settings.status.storeFailed")
            }
        }
    }

    /// Attached to the root screen only, so pushed lists don't show it.
    @ViewBuilder
    private var reviewBanner: some View {
        if viewModel.pendingCount > 0 {
            ReviewBanner(pendingCount: viewModel.pendingCount, openReview: openReview)
        }
    }

    private var guideCard: some View {
        card {
            VStack(alignment: .leading, spacing: 6) {
                Label("summary.never.title", systemImage: "bell.badge")
                    .font(.headline)
                Text("summary.never.body")
                    .font(.subheadline)
                    .foregroundStyle(Color(.inkSecondary))
            }
            Button {
                isShowingShortcutSetup = true
            } label: {
                Text("setup.title")
                    .foregroundStyle(.background)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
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

    /// Loads another month and animates to it. A step that leaves the same month on screen, such as from one empty
    /// month to the next, ends here, so a later change on its own doesn't animate.
    private func stepMonth(forward: Bool, load: @MainActor () async -> Void) async {
        let monthBefore = loadedMonth
        let stepID = monthStep.begin(forward: forward)
        await load()
        if loadedMonth == monthBefore {
            monthStep.finish(stepID)
        }
    }

    /// Shared by the kind and chart-mode switches; a plain ease under Reduce Motion.
    private var switchAnimation: Animation {
        SummaryMotion.modeSwitch(reduceMotion: reduceMotion)
    }

    /// The month whose numbers are on screen; nil while loading or when it has none.
    private var loadedMonth: Date? {
        guard case .loaded(let summary) = viewModel.state else {
            return nil
        }
        return summary.monthStart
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

    private func route(for item: CategoryTotal, in summary: MonthlySummary) -> TransactionListRoute {
        TransactionListRoute(
            scope: .category(id: item.category?.id, monthStart: summary.monthStart, kind: summary.kind),
            title: CategoryDisplayName.name(for: item.category, language: AppLanguage(locale: locale)),
            zoomSource: nil
        )
    }

    private func route(forDay day: Date, kind: CategoryKind, zoomSource: Date? = nil) -> TransactionListRoute {
        TransactionListRoute(
            scope: .day(day, kind: kind),
            title: day.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(locale)),
            zoomSource: zoomSource
        )
    }
}
