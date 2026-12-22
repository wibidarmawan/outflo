//
//  SummaryView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// A list a Summary slice, bar or row pushes.
struct TransactionListRoute: Hashable {
    let scope: TransactionScope
    /// The category name or the day, in the language chosen when it was opened.
    let title: String
}

/// The Summary tab: month stepper, income/expenses/net, Expenses/Income and Categories/Daily charts, the "to review" row and the category list.
struct SummaryView: View {
    // MARK: - Constants

    /// A resolved string, not a key: the navigation bar keeps a key's old translation after an in-app language change.
    private static let titleKey = "tab.summary"
    /// Both charts share this height so the list below never moves when the mode changes.
    private static let chartHeight: CGFloat = 220
    private static let modeTransitionScale: CGFloat = 0.92
    /// The chart area has a fixed height, so its text stops growing here; the list below keeps every size.
    private static let chartMaximumTypeSize = DynamicTypeSize.xxxLarge

    // MARK: - Properties

    @State private var viewModel: SummaryViewModel
    @State private var path: [TransactionListRoute] = []
    @State private var addFormViewModel: TransactionFormViewModel?
    @State private var isShowingShortcutSetup = false
    @State private var scanViewModel: ReceiptScanViewModel
    /// The camera or photo picker opened from the + menu.
    @State private var receiptSource: ReceiptSource?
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
            List {
                storeFailedSection
                    .surfaceRows()
                controlsSection
                content
                    .surfaceRows()
            }
            .listStyle(.insetGrouped)
            .groundBackground()
            .listSectionSpacing(.compact)
            .navigationTitle(Localizer.string(Self.titleKey, language: AppLanguage(locale: locale)))
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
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
        Menu("summary.add", systemImage: "plus") {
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
        }
    }

    // MARK: - Sections

    /// Month stepper, totals, both pickers and the chart (or its stand-in) share one clear section, so no section gap splits them.
    private var controlsSection: some View {
        Section {
            monthStepper
            switch viewModel.state {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: Self.chartHeight)
            case .neverReceived:
                EmptyView()
            case .emptyMonth:
                emptyLine(for: viewModel.summaryKind)
                    .frame(maxWidth: .infinity, alignment: .center)
            case .loaded(let summary):
                SummaryTotalsRow(summary: summary)
                kindPicker
                modePicker
                chartArea(summary)
            }
        }
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading, .emptyMonth:
            reviewSection
        case .neverReceived:
            guideCard
            reviewSection
        case .loaded(let summary):
            reviewSection
            categoriesSection(summary)
        }
    }

    /// Records only last until the app closes; said here too, since Settings is easy to miss.
    @ViewBuilder
    private var storeFailedSection: some View {
        if viewModel.storeFailed {
            Section {
                NeedsCheckLabel("settings.status.storeFailed")
            }
        }
    }

    @ViewBuilder
    private var reviewSection: some View {
        if viewModel.pendingCount > 0 {
            Section {
                ReviewPromptRow(pendingCount: viewModel.pendingCount, openReview: openReview)
            }
        }
    }

    private func categoriesSection(_ summary: MonthlySummary) -> some View {
        Section {
            ForEach(Array(summary.categories.enumerated()), id: \.offset) { _, item in
                NavigationLink(value: route(for: item, in: summary)) {
                    CategoryTotalRow(item: item)
                }
            }
        }
    }

    private var guideCard: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Label("summary.never.title", systemImage: "bell.badge")
                    .font(.headline)
                Text("summary.never.body")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
            Button("setup.title") {
                isShowingShortcutSetup = true
            }
        }
    }

    // MARK: - Controls

    private var monthStepper: some View {
        MonthStepper(
            month: viewModel.month,
            canGoToNextMonth: viewModel.canGoToNextMonth,
            previousMonth: viewModel.previousMonth,
            nextMonth: viewModel.nextMonth
        )
    }

    private var kindPicker: some View {
        Picker("summary.kind", selection: summaryKindBinding) {
            Text("summary.kind.expense").tag(CategoryKind.expense)
            Text("summary.kind.income").tag(CategoryKind.income)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    private var modePicker: some View {
        Picker("summary.chartMode", selection: chartModeBinding) {
            Text("summary.mode.categories").tag(SummaryChartMode.categories)
            Text("summary.mode.daily").tag(SummaryChartMode.daily)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    // MARK: - Chart

    /// The chosen kind's chart, or its empty line when the month has nothing of that kind; the height never changes.
    private func chartArea(_ summary: MonthlySummary) -> some View {
        ZStack {
            kindContent(summary)
                .id(summary.kind)
                .transition(modeTransition)
        }
        .frame(height: Self.chartHeight)
        .dynamicTypeSize(...Self.chartMaximumTypeSize)
    }

    /// One kind's chart or empty line; a new kind replaces it whole, so the two kinds' charts never morph into each other.
    @ViewBuilder
    private func kindContent(_ summary: MonthlySummary) -> some View {
        if summary.total == 0 {
            emptyLine(for: summary.kind)
        } else {
            chart(summary)
        }
    }

    @ViewBuilder
    private func chart(_ summary: MonthlySummary) -> some View {
        switch viewModel.chartMode {
        case .categories:
            CategoryDonutChart(summary: summary) { item in
                path.append(route(for: item, in: summary))
            }
            .transition(modeTransition)
        case .daily:
            DailyBarsChart(summary: summary) { day in
                path.append(route(forDay: day, kind: summary.kind))
            }
            .transition(modeTransition)
        }
    }

    @ViewBuilder
    private func emptyLine(for kind: CategoryKind) -> some View {
        switch kind {
        case .expense:
            Text("summary.empty \(monthName)")
                .foregroundStyle(.secondary)
        case .income:
            Text("summary.empty.income \(monthName)")
                .foregroundStyle(.secondary)
        }
    }

    /// Scale and fade between the charts; a plain crossfade under Reduce Motion.
    private var modeTransition: AnyTransition {
        reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: Self.modeTransitionScale))
    }

    /// Shared by the kind and chart-mode switches; a plain ease under Reduce Motion.
    private var switchAnimation: Animation {
        reduceMotion ? .easeInOut : .snappy
    }

    // MARK: - Bindings

    private var summaryKindBinding: Binding<CategoryKind> {
        Binding(
            get: { viewModel.summaryKind },
            set: { kind in
                withAnimation(switchAnimation) {
                    viewModel.setSummaryKind(kind)
                }
            }
        )
    }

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
            title: CategoryDisplayName.name(for: item.category, language: AppLanguage(locale: locale))
        )
    }

    private func route(forDay day: Date, kind: CategoryKind) -> TransactionListRoute {
        TransactionListRoute(
            scope: .day(day, kind: kind),
            title: day.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(locale))
        )
    }

    // MARK: - Text

    private var monthName: String {
        viewModel.month.formatted(.dateTime.month(.wide).locale(locale))
    }
}
