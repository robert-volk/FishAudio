import SwiftUI

@main
struct CompanionApp: App {
    @StateObject private var settings = AppSettings.shared

    var body: some Scene {
        WindowGroup {
            AgentView()
                .environmentObject(settings)
                .preferredColorScheme(.dark)
        }
    }
}
