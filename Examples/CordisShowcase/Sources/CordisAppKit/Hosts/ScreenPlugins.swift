import Cordis

// The app's own screens are plugins too: each installs its destination, and the host lists none.

/// Installs the "add a feature" search destination.
public enum SearchPlugin: Plugin {
    public static let inject = Inject(required: [
        NavigationKey.self, FeatureCatalogKey.self, PluginManagerKey.self
    ])

    public static func apply(_ ctx: Context, config: Void) async throws {
        let catalog = try ctx.require(FeatureCatalogKey.self)
        let manager = try ctx.require(PluginManagerKey.self)
        try await ctx.installDestination(Destination(
            id: "search",
            title: "Search",
            systemImage: "magnifyingglass",
            order: 120,
            section: nil,
            isSearch: true
        ) {
            SearchScreenModel(features: FeaturesModel(catalog: catalog, manager: manager))
        })
    }
}

/// Installs the plugin manager destination.
public enum PluginManagerScreenPlugin: Plugin {
    public static let inject = Inject(required: [
        NavigationKey.self, FeatureCatalogKey.self, PluginManagerKey.self
    ])

    public static func apply(_ ctx: Context, config: Void) async throws {
        let catalog = try ctx.require(FeatureCatalogKey.self)
        let manager = try ctx.require(PluginManagerKey.self)
        try await ctx.installDestination(Destination(
            id: "plugins",
            title: "Plugins",
            systemImage: "puzzlepiece.extension",
            order: 100,
            section: .app
        ) {
            PluginManagerScreenModel(features: FeaturesModel(catalog: catalog, manager: manager))
        })
    }
}

/// Installs the settings destination, except on the Mac, which has its own Settings window.
public enum SettingsScreenPlugin: Plugin {
    public static let inject = Inject(required: [
        NavigationKey.self, SettingsRegistryKey.self, PluginManagerKey.self
    ])

    public static func apply(_ ctx: Context, config: Void) async throws {
        let registry = try ctx.require(SettingsRegistryKey.self)
        let manager = try ctx.require(PluginManagerKey.self)
        try await ctx.installDestination(Destination(
            id: "settings",
            title: "Settings",
            systemImage: "gear",
            order: 110,
            section: .app,
            platforms: [.phone, .pad]
        ) {
            SettingsModel(registry: registry, manager: manager)
        })
    }
}

extension BundledPlugin {
    /// The app's own screens: search, plugin manager and settings.
    public static let standardScreens: [BundledPlugin] = [
        BundledPlugin(SearchPlugin.self),
        BundledPlugin(PluginManagerScreenPlugin.self),
        BundledPlugin(SettingsScreenPlugin.self)
    ]
}
