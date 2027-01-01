import SwiftData
import SwiftUI

@main struct StowedApp: App {
    init() {
        // SwiftUI has no way to colour navigation titles.
        let ink = [NSAttributedString.Key.foregroundColor: UIColor(resource: .ink)]
        UINavigationBar.appearance().titleTextAttributes = ink
        UINavigationBar.appearance().largeTitleTextAttributes = ink
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: Trip.self)
    }
}
