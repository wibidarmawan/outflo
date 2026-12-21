//
//  ShortcutSetupTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Domain
import Foundation
import Testing
@testable import Outflo

@MainActor
@Suite struct ShortcutSetupTests {
    private let validLink = "https://www.icloud.com/shortcuts/abc"

    @Test func automationLinkUsesFourInstallSteps() throws {
        let expectedURL = try #require(URL(string: validLink))
        let mode = ShortcutSetup.mode(link: validLink, carriesAutomation: true)

        #expect(mode == .automationLink(expectedURL))
        #expect(ShortcutSetup.steps(for: mode).map(\.id) == [.install, .open, .apps, .enable])
        #expect(ShortcutSetup.addButtonURL(for: mode) == expectedURL)
    }

    @Test func actionLinkAddsCreateSteps() throws {
        let expectedURL = try #require(URL(string: validLink))
        let mode = ShortcutSetup.mode(link: validLink, carriesAutomation: false)

        #expect(mode == .actionLink(expectedURL))
        #expect(ShortcutSetup.steps(for: mode).map(\.id) == [.install, .create, .runShortcut, .enable])
        #expect(ShortcutSetup.addButtonURL(for: mode) == expectedURL)
    }

    @Test func missingLinkUsesManualSteps() {
        let mode = ShortcutSetup.mode(link: nil, carriesAutomation: true)

        #expect(mode == .manual)
        #expect(ShortcutSetup.steps(for: mode).map(\.id) == [.manualOpen, .manualTrigger, .manualAction, .enable])
        #expect(ShortcutSetup.addButtonURL(for: mode) == ShortcutSetup.shortcutsAppURL)
    }

    @Test func nonICloudLinkUsesManualSteps() {
        let invalidLinks = [
            "http://www.icloud.com/shortcuts/abc",
            "https://example.com/shortcuts/abc",
            "https://www.icloud.com/photos/abc",
            "",
        ]

        for link in invalidLinks {
            #expect(ShortcutSetup.mode(link: link, carriesAutomation: true) == .manual)
        }
    }

    @Test func languageNoteSitsOnTheAppsStep() throws {
        let url = try #require(URL(string: validLink))
        let expectedNoteSteps: [(ShortcutSetupMode, ShortcutSetupStep.Kind)] = [
            (.automationLink(url), .apps),
            (.actionLink(url), .create),
            (.manual, .manualTrigger),
        ]

        for (mode, expectedKind) in expectedNoteSteps {
            let stepsWithNote = ShortcutSetup.steps(for: mode).filter { $0.note != nil }
            #expect(stepsWithNote.count == 1)
            #expect(stepsWithNote.first?.id == expectedKind)
        }
    }

    @Test func onlyTheLastStepShowsTheExample() throws {
        let url = try #require(URL(string: validLink))
        let modes: [ShortcutSetupMode] = [.automationLink(url), .actionLink(url), .manual]

        for mode in modes {
            let steps = ShortcutSetup.steps(for: mode)
            let exampleSteps = steps.filter(\.showsAutomationExample)
            #expect(exampleSteps.count == 1)
            #expect(exampleSteps.first?.id == .enable)
            #expect(steps.last?.id == .enable)
        }
    }

    @Test func manualStepsMentionApp() {
        #expect(Localizer.string("setup.manual.action.body", language: .english).contains("App"))
        #expect(Localizer.string("setup.manual.action.body", language: .indonesian).contains("App"))
    }

    @Test func everyModeShowsOldAutomationFooter() {
        #expect(ShortcutSetup.footerKeys.contains("setup.footer.oldAutomation"))
    }
}
