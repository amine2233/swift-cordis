import Cordis

/// The composition root of a pluggable app: hosts, adapters and bundled plugins.
/// It installs no destination, settings section or catalog entry itself.
@CordisActor
public final class PluggableApp {
    /// The root of the plugin graph.
    public let context: Context
    /// The installed destinations.
    public nonisolated let navigation: any NavigationRegistry
    /// The installed settings sections.
    public nonisolated let settings: any SettingsRegistry
    /// The listed features.
    public nonisolated let catalog: any FeatureCatalog
    /// Enables, disables and reconfigures features.
    public nonisolated let manager: any PluginManager

    private init(
        context: Context,
        navigation: any NavigationRegistry,
        settings: any SettingsRegistry,
        catalog: any FeatureCatalog,
        manager: any PluginManager
    ) {
        self.context = context
        self.navigation = navigation
        self.settings = settings
        self.catalog = catalog
        self.manager = manager
    }

    /// Builds the graph and restores the enabled features.
    ///
    /// - Parameters:
    ///   - storage: where settings and the enabled set are saved.
    ///   - platform: decides which destinations are shown.
    ///   - screens: the app's own screens.
    ///   - plugins: the features offered in the catalog, and their adapters.
    public static func launch(
        storage: any PluginStorage,
        platform: HostPlatform,
        screens: [BundledPlugin] = BundledPlugin.standardScreens,
        plugins: [BundledPlugin]
    ) async throws -> PluggableApp {
        let context = Context.root()

        try await context.provide(SettingsStoreKey.self, storage)
        try await context.provide(EnabledFeaturesStoreKey.self, storage)

        await context.plugin(
            NavigationHostPlugin.self,
            DefaultContributionRegistry<Destination> { $0.platforms.contains(platform) }
        )
        await context.plugin(SettingsHostPlugin.self, DefaultContributionRegistry<SettingsSection>())
        await context.plugin(CatalogHostPlugin.self, DefaultContributionRegistry<FeatureModule>())
        await context.plugin(PluginManagerHostPlugin.self)

        for plugin in plugins + screens {
            try await plugin.load(context)
        }

        let app = try PluggableApp(
            context: context,
            navigation: context.require(NavigationKey.self),
            settings: context.require(SettingsRegistryKey.self),
            catalog: context.require(FeatureCatalogKey.self),
            manager: context.require(PluginManagerKey.self)
        )
        await app.manager.restore()
        return app
    }

    /// Unloads every plugin, which also ends the streams. The persisted choices are kept.
    public func shutdown() async {
        await context.dispose()
    }
}
