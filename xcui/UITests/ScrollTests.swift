import XCTest
import ObjectiveC

// Настоящие касания в Mobile Safari: медленные свайпы с паузами, без инерции.
// Параметры приходят через переменные TEST_RUNNER_* (xcodebuild убирает префикс):
//   CHECK_URL, CHECK_STEPS (число свайпов), CHECK_PX (пикселей за свайп, ~40–80),
//   CHECK_SPEED (скорость пальца, pt/s), CHECK_PAUSE (сек паузы после свайпа), CHECK_WAIT (сек после загрузки).
final class ScrollTests: XCTestCase {

    // XCUITest перед каждым действием ждёт, пока приложение «успокоится».
    // На странице с видео/анимацией Safari не успокаивается никогда → каждый свайп ждёт таймаут.
    // Отключаем это ожидание (подмена приватного метода только в процессе теста).
    @objc func ioscheckNoWait(_ a: Bool) {}
    @objc func ioscheckNoWait2(_ a: Bool, isPreEvent b: Bool) {}

    static func disableQuiescence() {
        guard let cls = objc_getClass("XCUIApplicationProcess") as? AnyClass else { print("ios-check: no XCUIApplicationProcess"); return }
        let pairs: [(String, Selector)] = [
            ("waitForQuiescenceIncludingAnimationsIdle:", #selector(ioscheckNoWait(_:))),
            ("waitForQuiescenceIncludingAnimationsIdle:isPreEvent:", #selector(ioscheckNoWait2(_:isPreEvent:))),
        ]
        for (name, repl) in pairs {
            if let orig = class_getInstanceMethod(cls, Selector((name))),
               let new = class_getInstanceMethod(ScrollTests.self, repl) {
                method_setImplementation(orig, method_getImplementation(new))
                print("ios-check: quiescence wait disabled (\(name))")
            }
        }
    }

    func log(_ s: String) { print("ios-check: \(Date().timeIntervalSince1970) \(s)") }

    func testSlowScroll() throws {
        Self.disableQuiescence()
        let env = ProcessInfo.processInfo.environment
        let url = env["CHECK_URL"] ?? "https://example.com"
        let steps = Int(env["CHECK_STEPS"] ?? "40") ?? 40
        let px = Double(env["CHECK_PX"] ?? "60") ?? 60
        let speed = Double(env["CHECK_SPEED"] ?? "120") ?? 120
        let pause = Double(env["CHECK_PAUSE"] ?? "0.6") ?? 0.6
        let wait = Double(env["CHECK_WAIT"] ?? "6") ?? 6

        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        log("launch safari")
        safari.activate()
        log("open \(url)")
        safari.open(URL(string: url)!)
        Thread.sleep(forTimeInterval: wait)

        // Подсказки Safari (iOS 26: «View Bookmarks, Share Menu…») — закрыть крестиком
        for label in ["Close", "Закрыть", "Continue", "Not Now", "Продолжить", "Не сейчас"] {
            let b = safari.buttons[label].firstMatch
            if b.exists { b.tap(); log("tapped \(label)"); Thread.sleep(forTimeInterval: 0.8) }
        }

        let height = Double(safari.frame.height)
        let dy = px / max(height, 1)
        log("steps=\(steps) px=\(px) speed=\(speed) screenH=\(height)")

        for i in 1...steps {
            let start = safari.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.60))
            let end = safari.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.60 - dy))
            // держим палец в конце — чтобы не было «броска» по инерции
            start.press(forDuration: 0.05, thenDragTo: end,
                        withVelocity: XCUIGestureVelocity(CGFloat(speed)),
                        thenHoldForDuration: 0.25)
            Thread.sleep(forTimeInterval: pause)
            log("swipe \(i)")
        }
    }
}
