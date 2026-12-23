//
//  ShortcutSetupSheet.swift
//  Outflo
//
//  Created by Wibi Darmawan on 21/12/26.
//

import SwiftUI

/// Guided four-step sheet for installing and enabling the Outflo Shortcuts automation.
struct ShortcutSetupSheet: View {
    // MARK: - Constants

    /// Corner radius of the automation example screenshot.
    private static let exampleCornerRadius: CGFloat = 20

    // MARK: - Properties

    /// The setup mode that determines the step sequence and primary button action.
    let mode: ShortcutSetupMode

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    /// Creates a shortcut setup sheet for the given mode.
    /// - Parameter mode: The setup mode to display. Defaults to ``ShortcutSetup/currentMode``.
    init(mode: ShortcutSetupMode = ShortcutSetup.currentMode) {
        self.mode = mode
    }

    // MARK: - Body

    var body: some View {
        let steps = ShortcutSetup.steps(for: mode)

        NavigationStack {
            List {
                ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                    if index == steps.count - 1 {
                        Section {
                            stepContent(step, at: index)
                        } footer: {
                            footerContent
                        }
                    } else {
                        Section {
                            stepContent(step, at: index)
                        }
                    }
                }
                .surfaceRows()
            }
            .listStyle(.insetGrouped)
            .groundBackground()
            .navigationTitle("setup.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    SheetPrimaryButton(titleKey: "setup.done", isEnabled: true) {
                        dismiss()
                    }
                }
            }
        }
        .tint(.accentColor)
    }

    // MARK: - Subviews

    @ViewBuilder
    private func stepContent(_ step: ShortcutSetupStep, at index: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: ShortcutSetup.numberSymbol(forStepAt: index))
                    .font(.headline)
                    .foregroundStyle(Color(.ink))
                    .accessibilityHidden(true)

                Text(step.title)
                    .font(.headline)
                    .foregroundStyle(Color(.ink))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(step.body)
                .font(.body)
                .foregroundStyle(Color(.ink))
                .fixedSize(horizontal: false, vertical: true)

            if let note = step.note {
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(Color(.inkSecondary))
                    .fixedSize(horizontal: false, vertical: true)
            }

            if showsAddButton(for: step), let url = ShortcutSetup.addButtonURL(for: mode) {
                addButton(opening: url)
                    .padding(.top, 4)
            }

            if step.showsAutomationExample {
                automationExampleImage
                    .padding(.top, 4)
            }
        }
        .padding(.vertical, 4)
    }

    private func addButton(opening url: URL) -> some View {
        Button {
            openURL(url)
        } label: {
            Text(ShortcutSetup.addButtonTitle(for: mode))
                .fontWeight(.semibold)
                // The fill is the accent tint, so the title takes the background color to stay readable.
                .foregroundStyle(Color(.ground))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
    }

    private var automationExampleImage: some View {
        Image(.automationExample)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(maxWidth: .infinity)
            .clipShape(.rect(cornerRadius: Self.exampleCornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Self.exampleCornerRadius, style: .continuous)
                    .strokeBorder(.separator, lineWidth: 0.5)
            }
            .accessibilityLabel("setup.enable.imageLabel")
    }

    private var footerContent: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(ShortcutSetup.footerKeys, id: \.self) { key in
                Text(LocalizedStringKey(key))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(Color(.inkSecondary))
    }

    // MARK: - Actions

    private func showsAddButton(for step: ShortcutSetupStep) -> Bool {
        step.id == .install || step.id == .manualOpen
    }
}

#Preview("Automation Link") {
    if let url = URL(string: "https://www.icloud.com/shortcuts/b58347e361e449f09161abba2c9e9d91") {
        ShortcutSetupSheet(mode: .automationLink(url))
    }
}

#Preview("Action Link") {
    if let url = URL(string: "https://www.icloud.com/shortcuts/b58347e361e449f09161abba2c9e9d91") {
        ShortcutSetupSheet(mode: .actionLink(url))
    }
}

#Preview("Manual") {
    ShortcutSetupSheet(mode: .manual)
}
