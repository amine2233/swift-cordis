import Observation

/// The settings screen: the sections installed by loaded plugins, and their values.
@MainActor
@Observable
public final class SettingsModel: DestinationScreen {
    public private(set) var sections: [SettingsSection] = []
    /// Why the last change of a feature was refused.
    public private(set) var rejections: [FeatureID: String] = [:]
    private var values: [FeatureID: SettingsValues] = [:]
    private let registry: any SettingsRegistry
    private let manager: any PluginManager

    /// Creates a model of `registry` and `manager`.
    public init(registry: any SettingsRegistry, manager: any PluginManager) {
        self.registry = registry
        self.manager = manager
    }

    /// The current value of `field`.
    public func value(of field: SettingField, in feature: FeatureID) -> SettingValue {
        (values[feature] ?? SettingsValues())[field]
    }

    /// Saves and hot-applies a value.
    @discardableResult
    public func setValue(
        _ value: SettingValue,
        of field: SettingField,
        in feature: FeatureID
    ) async -> SettingChangeOutcome {
        let outcome = await manager.setValue(value, forField: field.id, of: feature)
        if case let .rejected(reason) = outcome {
            rejections[feature] = reason
        } else {
            rejections[feature] = nil
        }
        return outcome
    }

    /// Follows the registry and the manager until cancelled or the app shuts down.
    public func observe() async {
        async let sections: Void = observeSections()
        async let values: Void = observeValues()
        _ = await (sections, values)
    }

    private func observeSections() async {
        for await contributions in await registry.updates() {
            sections = contributions.map(\.item)
        }
    }

    private func observeValues() async {
        for await states in await manager.updates() {
            values = Dictionary(uniqueKeysWithValues: states.map { ($0.id, $0.values) })
        }
    }
}
