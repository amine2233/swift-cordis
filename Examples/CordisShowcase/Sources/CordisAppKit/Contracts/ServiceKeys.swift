import Cordis

// Plugins only ever see these protocols; the composition root picks the implementations.

/// The navigation host.
public enum NavigationKey: ServiceKey { public typealias Value = any NavigationRegistry }
/// The settings screen.
public enum SettingsRegistryKey: ServiceKey { public typealias Value = any SettingsRegistry }
/// The searchable list of features.
public enum FeatureCatalogKey: ServiceKey { public typealias Value = any FeatureCatalog }
/// Enable, disable and reconfigure features.
public enum PluginManagerKey: ServiceKey { public typealias Value = any PluginManager }
/// Setting persistence.
public enum SettingsStoreKey: ServiceKey { public typealias Value = any SettingsStore }
/// Persistence of the enabled set.
public enum EnabledFeaturesStoreKey: ServiceKey { public typealias Value = any EnabledFeaturesStore }

/// The destination a plugin installed, to update while the plugin lives.
@CordisActor
public struct InstalledDestination: Sendable {
    let registry: any NavigationRegistry
    let registration: RegistrationID

    /// Shows `count` on the destination; `nil` or zero hides the badge.
    public func setBadge(_ count: Int?) {
        let badge = count == 0 ? nil : count
        let current = registry.contributions.first { $0.registration == registration }
        guard current?.item.badge != badge else { return }

        registry.update(registration) { $0.badge = badge }
    }
}

extension Context {
    /// Installs a destination for as long as this context lives. There is no matching "uninstall":
    /// disposing the plugin removes it.
    @discardableResult
    public func installDestination(_ destination: Destination) async throws -> InstalledDestination {
        let registry = try require(NavigationKey.self)
        let registration = install(destination, into: registry)
        return InstalledDestination(registry: registry, registration: registration)
    }

    /// Installs a settings section for as long as this context lives.
    public func installSettings(_ section: SettingsSection) async throws {
        _ = try install(section, into: require(SettingsRegistryKey.self))
    }

    /// Lists `feature` in the catalog for as long as this context lives. The feature will be
    /// loaded as a child of this context, so unlisting it also unloads it.
    public func listFeature<F: FeaturePlugin>(_ feature: F.Type) async throws {
        _ = try install(FeatureModule(feature, in: self), into: require(FeatureCatalogKey.self))
    }

    /// Calls `body` for each element of `stream` for as long as this context lives.
    public func follow<Element: Sendable>(
        _ stream: AsyncStream<Element>,
        _ body: @escaping @CordisActor @Sendable (Element) -> Void
    ) async throws {
        try await effect {
            let task = Task { @CordisActor in
                for await element in stream {
                    body(element)
                }
            }
            return {
                task.cancel()
                await task.value
            }
        }
    }

    private func install<R: ContributionRegistry>(_ item: R.Item, into registry: R) -> RegistrationID {
        let registration = registry.register(item)
        onDispose { registry.unregister(registration) }
        return registration
    }
}
