//
//  SettingsView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// The Settings tab: language, theme, the Shortcut Guide and the automation status.
struct SettingsView: View {
    // MARK: - Properties

    @Bindable var viewModel: SettingsViewModel
    @Environment(\.scenePhase) private var scenePhase

    // MARK: - Body

    var body: some View {
        NavigationStack {
            List {
                preferencesSection
                automationSection
            }
            .navigationTitle("tab.settings")
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else {
                return
            }
            await viewModel.load()
        }
    }

    // MARK: - Sections

    private var preferencesSection: some View {
        Section {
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
        } header: {
            Text("settings.section.preferences")
        } footer: {
            Text("settings.language.footer")
        }
    }

    private var automationSection: some View {
        Section {
            if viewModel.storeFailed {
                Label {
                    Text("settings.status.storeFailed")
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.yellow)
                }
            }
            statusRow
            NavigationLink("settings.shortcutGuide") {
                ShortcutGuideView()
            }
        } header: {
            Text("settings.section.automation")
        } footer: {
            if viewModel.lastReceivedAt == nil {
                Text("settings.status.noneFooter")
            }
        }
    }

    // MARK: - Subviews

    @ViewBuilder
    private var statusRow: some View {
        if let lastReceivedAt = viewModel.lastReceivedAt {
            LabeledContent {
                Text(lastReceivedAt, format: .relative(presentation: .named))
            } label: {
                Text("settings.status.lastReceived")
                Text(lastReceivedAt, format: .dateTime.day().month(.abbreviated).hour().minute())
            }
            if viewModel.ignoredCount > 0 {
                Text("settings.status.ignored \(viewModel.ignoredCount)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } else {
            Text("settings.status.none")
                .foregroundStyle(.secondary)
        }
    }
}
