/// The result of `Context.metrics()`: counts taken from one snapshot of the plugin graph.
public struct Metrics: Equatable, Sendable {
    /// Plugins waiting for their required services.
    public let pendingPlugins: Int
    /// Plugins whose `apply` is running.
    public let loadingPlugins: Int
    /// Plugins that are running.
    public let activePlugins: Int
    /// Plugins whose `apply` threw, or that were halted.
    public let failedPlugins: Int
    /// Disposed plugins. Always 0 for a live graph, because snapshots do not list them.
    public let disposedPlugins: Int
    /// Plugins stopped by restart-loop detection. They are also counted in `failedPlugins`.
    public let haltedPlugins: Int
    /// Published services, including those provided by root.
    public let slots: Int
    /// Required injections, whether the service is available or not.
    public let requiredDependencies: Int
    /// Optional injections, whether the service is available or not.
    public let optionalDependencies: Int
    /// Required or optional injections whose service is not available.
    public let missingDependencies: Int
    /// For each realm, the number of distinct plugins that declare (`Plugin.provides`), publish or inject
    /// a service in it.
    /// A plugin counts once per realm and may count in several; a plugin with no service is in no realm.
    /// Root is never counted, and a realm with no plugin has no entry.
    public let pluginsPerRealm: [String: Int]
}
