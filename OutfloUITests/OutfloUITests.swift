//
//  OutfloUITests.swift
//  OutfloUITests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import XCTest

/// Launches the app; kept for later screenshot use.
final class OutfloUITests: XCTestCase {
    override func setUpWithError() throws {
        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false
    }

    /// Launches the app and checks that it reaches the foreground.
    @MainActor
    func testLaunch() throws {
        // UI tests must launch the application that they test.
        let app = XCUIApplication()
        app.launch()
        XCTAssertEqual(app.state, .runningForeground)
    }
}
