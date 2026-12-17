import Cordis

/// `PluginManager` over a Cordis graph: enable is `ctx.plugin`, disable is `handle.dispose`,
/// reconfigure is `handle.update`. Statuses follow the graph's `PluginStatusChanged` events.
@CordisActor
public final class CordisPluginManager: PluginManager {
    private let catalog: any FeatureCatalog
    private let settings: any SettingsStore
    private let enabledStore: any EnabledFeaturesStore
    private let batches: [any BatchUpdating]
    private let broadcaster = Broadcaster<[FeatureState]>([])
    private var handles: [FeatureID: any FeatureHandle] = [:]
    private var enabled: Set<FeatureID> = []
    private var lastOperation: Task<Void, Never>?

    /// Creates a manager of the features listed in `catalog`.
    ///
    /// - Parameters:
    ///   - context: where status changes of the graph are observed.
    ///   - batches: registries to publish once per operation, so a restart never shows as
    ///     a disappearing destination.
    public init(
        context: Context,
        catalog: any FeatureCatalog,
        settings: any SettingsStore,
        enabledStore: any EnabledFeaturesStore,
        batches: [any BatchUpdating] = []
    ) {
        self.catalog = catalog
        self.settings = settings
        self.enabledStore = enabledStore
        self.batches = batches
        context.on(PluginStatusChanged.self) { [weak self] _ in self?.publish() }
        publish()
    }

    private var modules: [FeatureModule] {
        catalog.contributions.map(\.item)
    }

    public var states: [FeatureState] {
        modules.map { module in
            FeatureState(id: module.id, status: status(of: module.id), values: values(of: module))
        }
    }

    public func updates() -> AsyncStream<[FeatureState]> {
        broadcaster.subscribe()
    }

    public func finish() {
        broadcaster.finish()
    }

    public func restore() async {
        await serialized { [self] in
            let defaults = modules.filter(\.descriptor.isEnabledByDefault).map(\.id)
            enabled = enabledStore.enabledFeatures() ?? Set(defaults)
            for module in modules where enabled.contains(module.id) {
                await load(module)
            }
        }
    }

    public func enable(_ id: FeatureID) async throws {
        let module = try module(id)
        await serialized { [self] in
            await load(module)
            enabled.insert(id)
            enabledStore.setEnabledFeatures(enabled)
        }
    }

    public func disable(_ id: FeatureID) async {
        await serialized { [self] in
            await handles.removeValue(forKey: id)?.dispose()
            if enabled.remove(id) != nil { enabledStore.setEnabledFeatures(enabled) }
        }
    }

    @discardableResult
    public func setValue(
        _ value: SettingValue,
        forField field: String,
        of id: FeatureID
    ) async -> SettingChangeOutcome {
        await serialized { [self] in
            await apply(value, forField: field, of: id)
        }
    }

    public func resetSettings(of id: FeatureID) async {
        await serialized { [self] in
            guard let module = try? module(id) else { return }

            for field in module.fields {
                settings.setValue(nil, forKey: key(id, field.id))
            }
            _ = await handles[id]?.update(SettingsValues())
        }
    }

    // MARK: Private

    private func apply(
        _ value: SettingValue,
        forField fieldID: String,
        of id: FeatureID
    ) async -> SettingChangeOutcome {
        guard let module = try? module(id),
              let field = module.fields.first(where: { $0.id == fieldID }) else {
            return .rejected("Unknown setting \(id).\(fieldID)")
        }
        guard field.accepts(value) else { return .rejected("Invalid value for \(field.title)") }

        var candidate = values(of: module)
        candidate[field] = value
        let outcome: SettingChangeOutcome
        if let handle = handles[id] {
            switch await handle.update(candidate) {
            case .applied: outcome = .applied
            case .unchanged: outcome = .unchanged
            case let .rejected(error): return .rejected(String(describing: error))
            }
        } else {
            do {
                try module.validate(candidate)
            } catch {
                return .rejected(String(describing: error))
            }
            outcome = .saved
        }
        settings.setValue(value, forKey: key(id, field.id))
        return outcome
    }

    private func load(_ module: FeatureModule) async {
        if let handle = handles[module.id], handle.status != .disposed { return }

        handles[module.id] = await module.load(values(of: module))
    }

    /// Runs operations one at a time, in call order: actor reentrancy would otherwise let a `disable`
    /// run while the matching `enable` is still loading.
    private func serialized<T: Sendable>(_ operation: @escaping @CordisActor () async -> T) async -> T {
        let previous = lastOperation
        let task = Task { @CordisActor [batches] in
            await previous?.value
            for batch in batches {
                batch.beginUpdates()
            }
            let result = await operation()
            for batch in batches {
                batch.endUpdates()
            }
            publish()
            return result
        }
        lastOperation = Task { @CordisActor in _ = await task.value }
        return await task.value
    }

    private func publish() {
        let states = states
        if states != broadcaster.value { broadcaster.send(states) }
    }

    private func module(_ id: FeatureID) throws -> FeatureModule {
        guard let module = modules.first(where: { $0.id == id }) else {
            throw PluginManagerError.unknownFeature(id)
        }

        return module
    }

    private func key(_ id: FeatureID, _ field: String) -> String {
        "\(id).\(field)"
    }

    private func values(of module: FeatureModule) -> SettingsValues {
        var values = SettingsValues()
        for field in module.fields {
            if let stored = settings.value(forKey: key(module.id, field.id)) {
                values[field] = stored
            }
        }
        return values
    }

    private func status(of id: FeatureID) -> FeatureStatus {
        switch handles[id]?.status {
        case nil, .disposed: .disabled
        case .pending: .pending
        case .loading: .loading
        case .active: .active
        case let .failed(message): .failed(message)
        }
    }
}
