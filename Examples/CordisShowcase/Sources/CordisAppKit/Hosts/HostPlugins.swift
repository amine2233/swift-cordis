import Cordis

// The hosts own the shared lists. They know nothing about what gets installed in them.
// Their configuration is the implementation the composition root picked.

/// Hosts the navigation destinations.
public enum NavigationHostPlugin: Plugin {
    public static func apply(_ ctx: Context, config: any NavigationRegistry) async throws {
        ctx.onDispose { config.finish() }
        try await ctx.provide(NavigationKey.self, config)
    }
}

/// Hosts the settings sections.
public enum SettingsHostPlugin: Plugin {
    public static func apply(_ ctx: Context, config: any SettingsRegistry) async throws {
        ctx.onDispose { config.finish() }
        try await ctx.provide(SettingsRegistryKey.self, config)
    }
}

/// Hosts the feature catalog.
public enum CatalogHostPlugin: Plugin {
    public static func apply(_ ctx: Context, config: any FeatureCatalog) async throws {
        ctx.onDispose { config.finish() }
        try await ctx.provide(FeatureCatalogKey.self, config)
    }
}

/// Provides the `PluginManager` over whatever the catalog lists.
public enum PluginManagerHostPlugin: Plugin {
    public static let inject = Inject(required: [
        NavigationKey.self,
        SettingsRegistryKey.self,
        FeatureCatalogKey.self,
        SettingsStoreKey.self,
        EnabledFeaturesStoreKey.self
    ])

    public static func apply(_ ctx: Context, config: Void) async throws {
        let manager = try CordisPluginManager(
            context: ctx,
            catalog: ctx.require(FeatureCatalogKey.self),
            settings: ctx.require(SettingsStoreKey.self),
            enabledStore: ctx.require(EnabledFeaturesStoreKey.self),
            batches: [
                ctx.require(NavigationKey.self),
                ctx.require(SettingsRegistryKey.self),
                ctx.require(FeatureCatalogKey.self)
            ]
        )
        ctx.onDispose { manager.finish() }
        try await ctx.provide(PluginManagerKey.self, manager)
    }
}
