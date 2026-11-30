import XCTest

final class SiftUITests: XCTestCase {
    @MainActor
    func testNavigationToDuplicatesAndProtection() {
        let app = XCUIApplication()
        app.launch()

        let duplicates = app.descendants(matching: .any)["sidebar-duplicates"].firstMatch
        XCTAssertTrue(duplicates.waitForExistence(timeout: 10))
        duplicates.click()
        XCTAssertTrue(app.staticTexts["Duplikate"].firstMatch.waitForExistence(timeout: 5))

        let protection = app.descendants(matching: .any)["sidebar-protection"].firstMatch
        XCTAssertTrue(protection.waitForExistence(timeout: 5))
        protection.click()
        XCTAssertTrue(app.staticTexts["Prüfen statt versprechen"].firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor
    func testUpdatesShowsSiftUpdateCard() {
        let app = XCUIApplication()
        app.launch()

        let updates = app.descendants(matching: .any)["sidebar-updates"].firstMatch
        XCTAssertTrue(updates.waitForExistence(timeout: 10))
        updates.click()
        XCTAssertTrue(app.staticTexts["Sift-Update"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Nach Sift-Updates suchen"].firstMatch.exists)
    }

    @MainActor
    func testLargeFilesShowsScopeAndFilters() {
        let app = XCUIApplication()
        app.launch()

        let large = app.descendants(matching: .any)["sidebar-largeFiles"].firstMatch
        XCTAssertTrue(large.waitForExistence(timeout: 10))
        large.click()
        XCTAssertTrue(app.staticTexts["Groß & alt"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["Kleine Dateien"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["Alle Dateien"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Durchsuchen"].firstMatch.exists)
    }

    @MainActor
    func testStorageOverviewShowsBreakdownAndCleanupEntryPoint() {
        let app = XCUIApplication()
        app.launch()

        let storage = app.descendants(matching: .any)["sidebar-storage"].firstMatch
        XCTAssertTrue(storage.waitForExistence(timeout: 10))
        storage.click()
        XCTAssertTrue(app.staticTexts["Speicherübersicht"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Speicher bereinigen"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["Gemessene Bereiche"].firstMatch.exists)
        XCTAssertTrue(app.buttons["Speicher jetzt messen"].firstMatch.exists)
    }

    @MainActor
    func testCleanupShowsScanScopeControl() {
        let app = XCUIApplication()
        app.launch()

        let cleanup = app.descendants(matching: .any)["sidebar-cleanup"].firstMatch
        XCTAssertTrue(cleanup.waitForExistence(timeout: 10))
        cleanup.click()
        XCTAssertTrue(app.staticTexts["Scan-Bereich"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["Ein Ordner"].firstMatch.exists)
        XCTAssertTrue(app.descendants(matching: .any)["Standardorte"].firstMatch.exists)
    }

    @MainActor
    func testCleanupStartsWithNoDestructiveSelection() {
        let app = XCUIApplication()
        app.launch()

        let cleanup = app.descendants(matching: .any)["sidebar-cleanup"].firstMatch
        XCTAssertTrue(cleanup.waitForExistence(timeout: 10))
        cleanup.click()
        XCTAssertTrue(app.buttons["Mac durchsuchen"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["In den Papierkorb"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["Bereit für die erste Prüfung"].waitForExistence(timeout: 5))
    }
}
