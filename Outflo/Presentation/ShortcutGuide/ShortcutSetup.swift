//
//  ShortcutSetup.swift
//  Outflo
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation
import SwiftUI

/// The active flow shown in the shortcut setup sheet.
enum ShortcutSetupMode: Equatable, Sendable {
    /// Installs both the Notification automation and the Log Transaction action from an iCloud link.
    case automationLink(URL)

    /// Installs the Log Transaction shortcut from an iCloud link, then guides creating the automation.
    case actionLink(URL)

    /// Guides building the automation manually in Shortcuts without a shared link.
    case manual
}

/// One numbered step displayed in the shortcut setup sheet.
struct ShortcutSetupStep: Identifiable {
    /// Identifies the role of a step across setup modes.
    enum Kind: Hashable, Sendable {
        case install
        case open
        case apps
        case enable
        case create
        case runShortcut
        case manualOpen
        case manualTrigger
        case manualAction
    }

    /// Stable identifier for this step.
    let id: Kind

    /// Localization key for the step headline.
    let title: LocalizedStringKey

    /// Localization key for the step instructions.
    let body: LocalizedStringKey

    /// Optional footnote localization key shown under the step body.
    let note: LocalizedStringKey?

    /// Whether this step displays the automation example screenshot.
    let showsAutomationExample: Bool

    /// Creates a shortcut setup step.
    /// - Parameters:
    ///   - id: The kind identifying this step.
    ///   - title: Localization key for the step title.
    ///   - body: Localization key for the step instructions.
    ///   - note: Optional footnote localization key.
    ///   - showsAutomationExample: Whether the automation example image appears in this step.
    init(
        id: Kind,
        title: LocalizedStringKey,
        body: LocalizedStringKey,
        note: LocalizedStringKey? = nil,
        showsAutomationExample: Bool = false
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.note = note
        self.showsAutomationExample = showsAutomationExample
    }
}

/// Resolves the shortcut setup mode, ordered steps, and action button metadata.
enum ShortcutSetup {
    // MARK: - Constants

    /// Shared iCloud link for the prebuilt Outflo shortcut, or `nil` when unavailable.
    static let sharedShortcutLink: String? = "https://www.icloud.com/shortcuts/b58347e361e449f09161abba2c9e9d91"

    /// Whether ``sharedShortcutLink`` installs the Notification automation as well as the action.
    static let linkCarriesAutomation = true

    /// Fallback URL that opens the Shortcuts app directly.
    static let shortcutsAppURL = URL(string: "shortcuts://")

    /// Localization keys displayed in the setup sheet footer in every mode.
    static let footerKeys = [
        "setup.footer.oldAutomation",
        "setup.footer.check",
    ]

    private static let allowedScheme = "https"
    private static let allowedHost = "www.icloud.com"
    private static let allowedPathPrefix = "/shortcuts/"

    // MARK: - Mode & Steps

    /// The mode derived from ``sharedShortcutLink`` and ``linkCarriesAutomation``.
    static var currentMode: ShortcutSetupMode {
        mode(link: sharedShortcutLink, carriesAutomation: linkCarriesAutomation)
    }

    /// Determines the setup mode from a candidate iCloud link and automation flag.
    /// - Parameters:
    ///   - link: Candidate iCloud shortcut URL string.
    ///   - carriesAutomation: Whether the shared shortcut includes the Notification automation trigger.
    /// - Returns: A link-based mode if the URL is a valid iCloud shortcut link; otherwise `.manual`.
    static func mode(link: String?, carriesAutomation: Bool) -> ShortcutSetupMode {
        guard
            let link,
            let url = URL(string: link),
            url.scheme == allowedScheme,
            url.host() == allowedHost,
            url.path().hasPrefix(allowedPathPrefix),
            url.path().count > allowedPathPrefix.count
        else {
            return .manual
        }

        return carriesAutomation ? .automationLink(url) : .actionLink(url)
    }

    /// Returns the ordered setup steps for the given mode.
    /// - Parameter mode: The resolved setup mode.
    /// - Returns: Four ordered steps ending with `.enable`.
    static func steps(for mode: ShortcutSetupMode) -> [ShortcutSetupStep] {
        switch mode {
        case .automationLink:
            [
                ShortcutSetupStep(
                    id: .install,
                    title: "setup.install.title",
                    body: "setup.install.automation"
                ),
                ShortcutSetupStep(
                    id: .open,
                    title: "setup.open.title",
                    body: "setup.open.body"
                ),
                ShortcutSetupStep(
                    id: .apps,
                    title: "setup.apps.title",
                    body: "setup.apps.body",
                    note: "setup.apps.languageNote"
                ),
                enableStep,
            ]
        case .actionLink:
            [
                ShortcutSetupStep(
                    id: .install,
                    title: "setup.install.title",
                    body: "setup.install.action"
                ),
                ShortcutSetupStep(
                    id: .create,
                    title: "setup.create.title",
                    body: "setup.create.body",
                    note: "setup.apps.languageNote"
                ),
                ShortcutSetupStep(
                    id: .runShortcut,
                    title: "setup.runShortcut.title",
                    body: "setup.runShortcut.body"
                ),
                enableStep,
            ]
        case .manual:
            [
                ShortcutSetupStep(
                    id: .manualOpen,
                    title: "setup.manual.open.title",
                    body: "setup.manual.open.body"
                ),
                ShortcutSetupStep(
                    id: .manualTrigger,
                    title: "setup.apps.title",
                    body: "setup.manual.trigger.body",
                    note: "setup.apps.languageNote"
                ),
                ShortcutSetupStep(
                    id: .manualAction,
                    title: "setup.manual.action.title",
                    body: "setup.manual.action.body"
                ),
                enableStep,
            ]
        }
    }

    /// Returns the URL opened by the primary action button for the given mode.
    /// - Parameter mode: The resolved setup mode.
    /// - Returns: The shared iCloud link for link modes, or ``shortcutsAppURL`` for `.manual`.
    static func addButtonURL(for mode: ShortcutSetupMode) -> URL? {
        switch mode {
        case .automationLink(let url), .actionLink(let url):
            url
        case .manual:
            shortcutsAppURL
        }
    }

    /// Returns the localized button title for the given mode.
    /// - Parameter mode: The resolved setup mode.
    /// - Returns: `setup.add` for link modes, or `setup.openShortcuts` for `.manual`.
    static func addButtonTitle(for mode: ShortcutSetupMode) -> LocalizedStringKey {
        switch mode {
        case .automationLink, .actionLink:
            "setup.add"
        case .manual:
            "setup.openShortcuts"
        }
    }

    /// Returns the SF Symbol name for a zero-based step index, e.g. `"1.circle.fill"`.
    /// - Parameter index: Zero-based step index.
    /// - Returns: The numbered circle SF Symbol name.
    static func numberSymbol(forStepAt index: Int) -> String {
        "\(index + 1).circle.fill"
    }

    private static var enableStep: ShortcutSetupStep {
        ShortcutSetupStep(
            id: .enable,
            title: "setup.enable.title",
            body: "setup.enable.body",
            showsAutomationExample: true
        )
    }
}
