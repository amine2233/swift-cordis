import CordisKernel

/// Counts plugins, services and dependencies.
struct MetricsVisitor: RuntimeVisitor {
    private var pending = 0
    private var loading = 0
    private var active = 0
    private var failed = 0
    private var disposed = 0
    private var halted = 0
    private var slots = 0
    private var required = 0
    private var optional = 0
    private var missing = 0
    private var pluginsByRealm: [String: Set<PluginID>] = [:]

    init() {}

    mutating func visit(_ plugin: PluginInfo) {
        switch plugin.status {
        case .pending: pending += 1
        case .loading: loading += 1
        case .active: active += 1
        case .failed: failed += 1
        case .disposed: disposed += 1
        }
        if plugin.isHalted { halted += 1 }
        for slot in plugin.provides {
            record(plugin.id, in: slot.realm)
        }
    }

    mutating func visit(_ slot: SlotInfo) {
        slots += 1
        if let provider = slot.provider { record(provider, in: slot.realm) }
    }

    mutating func visit(_ dependency: DependencyInfo) {
        if dependency.isRequired { required += 1 } else { optional += 1 }
        if !dependency.isAvailable { missing += 1 }
        record(dependency.plugin, in: dependency.slot.realm)
    }

    func makeMetrics() -> Metrics {
        Metrics(
            pendingPlugins: pending,
            loadingPlugins: loading,
            activePlugins: active,
            failedPlugins: failed,
            disposedPlugins: disposed,
            haltedPlugins: halted,
            slots: slots,
            requiredDependencies: required,
            optionalDependencies: optional,
            missingDependencies: missing,
            pluginsPerRealm: pluginsByRealm.mapValues(\.count)
        )
    }

    private mutating func record(_ plugin: PluginID, in realm: String) {
        pluginsByRealm[realm, default: []].insert(plugin)
    }
}
