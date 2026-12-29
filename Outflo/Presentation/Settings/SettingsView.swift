//
//  SettingsView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI
import UniformTypeIdentifiers

/// A screen pushed onto Settings.
enum SettingsRoute: Hashable {
    case categories
}

/// The Settings tab: language, theme, shortcut setup, the automation status, and exporting and restoring data.
struct SettingsView: View {
    // MARK: - Constants

    /// A resolved string, not a key: the navigation bar keeps a key's old translation after an in-app language change.
    private static let titleKey = "tab.settings"
    /// The menu shows its choice on one line and would cut "Bahasa Indonesia" above this size.
    private static let pickerMaximumTypeSize = DynamicTypeSize.accessibility2

    // MARK: - Properties

    @Bindable var viewModel: SettingsViewModel
    @Bindable var exportViewModel: ExportViewModel
    /// Its screens are presented by `RootView`, which outlives the tabs.
    let restoreViewModel: RestoreViewModel
    let makeCategorySettingsViewModel: () -> CategorySettingsViewModel
    @State private var isShowingShortcutSetup = false
    @State private var path: [SettingsRoute] = []
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale

    // MARK: - Body

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Group {
                    preferencesSection
                    categoriesSection
                    automationSection
                    DataSection(viewModel: exportViewModel, restoreViewModel: restoreViewModel)
                }
                .surfaceRows()
            }
            .groundBackground()
            .tabBarStaysWithRoot(isScreenOpen: !path.isEmpty)
            .navigationTitle(Localizer.string(Self.titleKey, language: AppLanguage(locale: locale)))
            .toolbarTitleDisplayMode(.inlineLarge)
            .navigationDestination(for: SettingsRoute.self) { route in
                switch route {
                case .categories:
                    CategorySettingsView(viewModel: makeCategorySettingsViewModel())
                }
            }
        }
        .sheet(isPresented: $isShowingShortcutSetup) {
            ShortcutSetupSheet()
                .limitedTextSize()
        }
        .fileExporter(
            isPresented: $exportViewModel.isShowingExporter,
            document: exportViewModel.document,
            contentType: .json,
            defaultFilename: exportViewModel.filename,
            onCompletion: exportViewModel.finish
        )
        .alert("backup.export.failed", isPresented: $exportViewModel.isShowingFailure) {
            Button("form.ok", role: .cancel) {}
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else {
                return
            }
            exportViewModel.load()
            await viewModel.load()
        }
    }

    // MARK: - Sections

    private var preferencesSection: some View {
        Section {
            Group {
                Picker("settings.language", selection: $viewModel.language) {
                    ForEach(AppLanguage.allCases, id: \.self) { language in
                        Text(language.titleKey).tag(language)
                    }
                }
                Picker("settings.theme", selection: $viewModel.theme) {
                    ForEach(AppTheme.allCases, id: \.self) { theme in
                        Text(theme.titleKey).tag(theme)
                    }
                }
            }
            .dynamicTypeSize(...Self.pickerMaximumTypeSize)
        } header: {
            Text("settings.section.preferences")
                .foregroundStyle(Color(.inkSecondary))
        } footer: {
            Text("settings.language.footer")
                .foregroundStyle(Color(.inkSecondary))
        }
    }

    private var categoriesSection: some View {
        Section {
            NavigationLink("settings.categories", value: SettingsRoute.categories)
        }
    }

    private var automationSection: some View {
        Section {
            if viewModel.storeFailed {
                NeedsCheckLabel("settings.status.storeFailed")
            }
            statusRow
            Button("setup.title") {
                isShowingShortcutSetup = true
            }
        } header: {
            Text("settings.section.automation")
                .foregroundStyle(Color(.inkSecondary))
        } footer: {
            if viewModel.lastReceivedAt == nil {
                Text("settings.status.noneFooter")
                    .foregroundStyle(Color(.inkSecondary))
            }
        }
    }

    // MARK: - Subviews

    @ViewBuilder
    private var statusRow: some View {
        if let lastReceivedAt = viewModel.lastReceivedAt {
            LabeledContent {
                Text(lastReceivedAt, format: .relative(presentation: .named))
                    .foregroundStyle(Color(.inkSecondary))
            } label: {
                Text("settings.status.lastReceived")
                Text(lastReceivedAt, format: .dateTime.day().month(.abbreviated).hour().minute())
                    .foregroundStyle(Color(.inkSecondary))
            }
            if viewModel.ignoredCount > 0 {
                Text("settings.status.ignored \(viewModel.ignoredCount)")
                    .font(.footnote)
                    .foregroundStyle(Color(.inkSecondary))
            }
        } else {
            Text("settings.status.none")
                .foregroundStyle(Color(.inkSecondary))
        }
    }
}
