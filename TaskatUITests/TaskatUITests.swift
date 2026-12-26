//
//  TaskatUITests.swift
//  TaskatUITests
//
//  Created by shioya86 on 2026/12/27.
//

import Testing
import XCUIAutomation

@MainActor
struct TaskatUITests {
    let app = XCUIApplication()

    init() {
        // UI tests must launch the application that they test.
        app.launch()
    }

    @Test func example() {
        // Use APIs like `#expect(...)` to check expected conditions.

        // XCUIAutomation Documentation
        // https://developer.apple.com/documentation/xcuiautomation

        // Swift Testing Documentation
        // https://developer.apple.com/documentation/testing
    }

}
