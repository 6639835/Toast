import SwiftUI
import Toast

@main
struct ToastDemoApp: App {
    var body: some Scene {
        WindowGroup {
            DemoContentView()
                .toastHost()
        }
    }
}
