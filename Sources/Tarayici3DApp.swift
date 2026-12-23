import SwiftUI

@main
struct Tarayici3DApp: App {
    @State private var model = ScanModel()

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
        }
    }
}
