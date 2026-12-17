#if canImport(SwiftUI)
import CordisAppKit
import Observation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Launches the app once and shares its view models between scenes.
@MainActor
@Observable
public final class PluggableAppSession {
    private(set) var navigation: NavigationModel?
    /// Backs the macOS Settings window, which lives outside the navigation host.
    private(set) var settings: SettingsModel?
    private(set) var failure: String?
    private var isStarting = false
    private let launch: @MainActor () async throws -> PluggableApp

    /// Creates a session that will start the app with `launch`.
    public init(launch: @escaping @MainActor () async throws -> PluggableApp) {
        self.launch = launch
    }

    func start() async {
        // Several scenes may ask at once: the flag is set before the first suspension.
        guard !isStarting else { return }

        isStarting = true
        do {
            let app = try await launch()
            settings = SettingsModel(registry: app.settings, manager: app.manager)
            navigation = NavigationModel(registry: app.navigation)
        } catch {
            failure = String(describing: error)
        }
    }
}

extension HostPlatform {
    /// The platform the process runs on.
    @MainActor public static var current: HostPlatform {
#if os(macOS)
        .mac
#elseif canImport(UIKit)
        UIDevice.current.userInterfaceIdiom == .pad ? .pad : .phone
#else
        .phone
#endif
    }
}

/// Shows `content` once the plugin graph is up.
struct SessionGate<Content: View>: View {
    let session: PluggableAppSession
    @ViewBuilder let content: (NavigationModel, SettingsModel) -> Content

    var body: some View {
        Group {
            if let navigation = session.navigation, let settings = session.settings {
                content(navigation, settings)
            } else if let failure = session.failure {
                ContentUnavailableView(
                    "Could not start",
                    systemImage: "exclamationmark.triangle",
                    description: Text(failure)
                )
            } else {
                ProgressView()
            }
        }
        .task { await session.start() }
    }
}
#endif
