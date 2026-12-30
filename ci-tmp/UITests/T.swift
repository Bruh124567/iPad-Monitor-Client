import XCTest
final class T: XCTestCase {
    func testTouches() {
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = XCUIApplication(bundleIdentifier: "__TARGET__")
        app.launch()
        sleep(8)   // the fake host connects
        func at(_ x: Double, _ y: Double) -> XCUICoordinate { app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
        at(0.5, 0.5).tap(); sleep(1)
        at(0.25, 0.25).press(forDuration: 1, thenDragTo: at(0.75, 0.75)); sleep(1)
        at(0.97, 0.08).doubleTap()
        let button = app.buttons["Settings"]
        XCTAssertTrue(button.waitForExistence(timeout: 2), "Settings button after double tap")
        sleep(5)
        at(0.97, 0.08).tap(); sleep(2)
        func shot(_ n: String) { try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/shot-\(n).png")) }
        at(0.97, 0.08).doubleTap()
        XCTAssertTrue(button.waitForExistence(timeout: 2)); button.tap()
        let toggle = app.switches["Trackpad mode"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5)); sleep(1); shot("off")
        let slider = app.sliders["Trackpad speed"]
        let scroll = app.sliders["Scroll speed"]
        XCTAssertFalse(scroll.exists && scroll.isHittable)
        XCTAssertFalse(slider.exists && slider.isHittable, "slider hidden while off")
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap(); sleep(1); shot("on")
        XCTAssertTrue(scroll.isHittable)
        XCTAssertEqual(scroll.frame.minX, slider.frame.minX, accuracy: 1)
        XCTAssertTrue(slider.isHittable, "slider shown while on")
        slider.adjust(toNormalizedSliderPosition: 1); sleep(1); shot("fast")
        app.buttons["Done"].tap(); sleep(5)
        at(0.5, 0.5).tap(); sleep(1)
        at(0.3, 0.5).press(forDuration: 0.05, thenDragTo: at(0.6, 0.5)); sleep(1)
        app.windows.firstMatch.twoFingerTap(); sleep(1)
        at(0.5, 0.5).doubleTap(); sleep(2)   // the fake host now switches touch off
        at(0.5, 0.5).tap(); sleep(1)
        app.terminate()
    }
}
