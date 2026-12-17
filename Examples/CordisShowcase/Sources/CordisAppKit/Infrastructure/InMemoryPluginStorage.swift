import Cordis

/// `PluginStorage` that lives only as long as the object: previews and tests.
@CordisActor
public final class InMemoryPluginStorage: PluginStorage {
    private var values: [String: SettingValue] = [:]
    private var enabled: Set<FeatureID>?

    /// Creates an empty storage, which reads as a first launch.
    public init() {}

    public func value(forKey key: String) -> SettingValue? {
        values[key]
    }

    public func setValue(_ value: SettingValue?, forKey key: String) {
        values[key] = value
    }

    public func enabledFeatures() -> Set<FeatureID>? {
        enabled
    }

    public func setEnabledFeatures(_ features: Set<FeatureID>) {
        enabled = features
    }
}
