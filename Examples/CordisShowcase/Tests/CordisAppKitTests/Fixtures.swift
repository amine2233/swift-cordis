import Cordis
import CordisAppKit

// An app built on CordisAppKit alone: nothing here comes from the sample features.

final class BlankScreen: DestinationScreen {}

private func blankDestination(_ descriptor: FeatureDescriptor) -> Destination {
    Destination(descriptor) { BlankScreen() }
}

struct NoSettings: FeatureConfiguration {
    static var fields: [SettingField] {
        []
    }

    init(values: SettingsValues) {}
}

enum PageFeature: FeaturePlugin {
    typealias Config = NoSettings

    nonisolated static let descriptor = FeatureDescriptor(
        id: "page",
        name: "Page",
        summary: "A page with a screen",
        keywords: ["résumé"],
        systemImage: "doc",
        order: 1
    )

    static let inject = Inject(required: [NavigationKey.self])

    static func apply(_ ctx: Context, config: Config) async throws {
        try await ctx.installDestination(blankDestination(descriptor))
    }
}

enum HeadlessFeature: FeaturePlugin {
    typealias Config = NoSettings

    nonisolated static let descriptor = FeatureDescriptor(
        id: "headless",
        name: "Logger",
        summary: "Works without a screen",
        keywords: [],
        systemImage: "gearshape.2",
        order: 2,
        isEnabledByDefault: true
    )

    static func apply(_ ctx: Context, config: Config) async throws {}
}

enum MacOnlyFeature: FeaturePlugin {
    typealias Config = NoSettings

    nonisolated static let descriptor = FeatureDescriptor(
        id: "mac-only",
        name: "Console",
        summary: "Only on the Mac",
        keywords: [],
        systemImage: "terminal",
        order: 3,
        platforms: [.mac]
    )

    static let inject = Inject(required: [NavigationKey.self])

    static func apply(_ ctx: Context, config: Config) async throws {
        try await ctx.installDestination(blankDestination(descriptor))
    }
}

/// A plugin that is not a feature: nobody lists it, it just installs itself.
enum ThirdPartyPlugin: Plugin {
    static let inject = Inject(required: [NavigationKey.self])

    static func apply(_ ctx: Context, config: Void) async throws {
        let destination = try await ctx.installDestination(
            Destination(id: "third", title: "Third", systemImage: "star", order: 1) { BlankScreen() }
        )
        destination.setBadge(3)
    }
}

/// Launches an app, runs `body`, and always shuts it down.
@CordisActor
func withApp(
    storage: any PluginStorage = InMemoryPluginStorage(),
    platform: HostPlatform = .phone,
    screens: [BundledPlugin] = [],
    plugins: [BundledPlugin] = [],
    _ body: @CordisActor (PluggableApp) async throws -> Void
) async throws {
    let app = try await PluggableApp.launch(
        storage: storage,
        platform: platform,
        screens: screens,
        plugins: plugins
    )
    do {
        try await body(app)
    } catch {
        await app.shutdown()
        throw error
    }
    await app.shutdown()
}

extension PluggableApp {
    var destinationIDs: [FeatureID] {
        navigation.contributions.map(\.item.id)
    }
}
