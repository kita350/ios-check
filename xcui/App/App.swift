import SwiftUI

// Пустое приложение-хост: нужно только чтобы запустить UI-тест, который управляет Safari.
@main
struct IOSCheckHostApp: App {
    var body: some Scene {
        WindowGroup { Text("ios-check host") }
    }
}
