#if canImport(SwiftUI)
import CordisAppKit
import CordisAppKitUI
import ShowcaseFeatures
import SwiftUI
#if os(macOS)
import AppKit
#endif

@main
struct ShowcaseApp: App {
    @State private var session = PluggableAppSession(launch: Self.launch)

    private static func launch() async throws -> PluggableApp {
        try await Showcase.launch(platform: .current)
    }

    init() {
#if os(macOS)
        // A SwiftPM executable has no bundle: ask for a Dock icon, menu bar and key window.
        NSApplication.shared.setActivationPolicy(.regular)
#endif
    }

    var body: some Scene {
        WindowGroup {
            PluggableAppView(session: session)
#if os(macOS)
                .frame(minWidth: 700, minHeight: 450)
                .onAppear { NSApplication.shared.activate() }
#endif
        }
#if os(macOS)
        Settings {
            PluggableAppSettingsView(session: session)
        }
#endif
    }
}
#else
@main
enum ShowcaseApp {
    static func main() {
        print("ShowcaseApp needs SwiftUI: run it on macOS or iOS. The core builds and tests here.")
    }
}
#endif
