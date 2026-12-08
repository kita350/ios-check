import XCTest

// Настоящие касания в Mobile Safari: медленные свайпы с паузами, без инерции.
// Параметры приходят через переменные TEST_RUNNER_* (xcodebuild убирает префикс):
//   CHECK_URL, CHECK_STEPS (число свайпов), CHECK_PX (пикселей за свайп, ~40–80),
//   CHECK_SPEED (скорость пальца, pt/s), CHECK_PAUSE (сек паузы после свайпа), CHECK_WAIT (сек после загрузки).
final class ScrollTests: XCTestCase {
    func testSlowScroll() throws {
        let env = ProcessInfo.processInfo.environment
        let url = env["CHECK_URL"] ?? "https://example.com"
        let steps = Int(env["CHECK_STEPS"] ?? "40") ?? 40
        let px = Double(env["CHECK_PX"] ?? "60") ?? 60
        let speed = Double(env["CHECK_SPEED"] ?? "120") ?? 120
        let pause = Double(env["CHECK_PAUSE"] ?? "0.6") ?? 0.6
        let wait = Double(env["CHECK_WAIT"] ?? "6") ?? 6

        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        safari.launch()
        safari.open(URL(string: url)!)
        Thread.sleep(forTimeInterval: wait)

        // Закрыть всплывающие подсказки Safari, если есть
        for label in ["Continue", "Not Now", "Close", "Продолжить", "Не сейчас", "Закрыть"] {
            let b = safari.buttons[label]
            if b.exists && b.isHittable { b.tap(); Thread.sleep(forTimeInterval: 0.8) }
        }

        let win = safari.windows.firstMatch
        let height = Double(win.frame.height)
        let dy = px / height  // доля экрана на один свайп
        print("ios-check: url=\(url) steps=\(steps) px=\(px) speed=\(speed) screenH=\(height)")

        for i in 1...steps {
            let start = win.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.62))
            let end = win.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.62 - dy))
            // держим палец в конце — чтобы не было «броска» по инерции
            start.press(forDuration: 0.05, thenDragTo: end,
                        withVelocity: XCUIGestureVelocity(CGFloat(speed)),
                        thenHoldForDuration: 0.25)
            Thread.sleep(forTimeInterval: pause)
            print("ios-check: swipe \(i)")
        }
    }
}
