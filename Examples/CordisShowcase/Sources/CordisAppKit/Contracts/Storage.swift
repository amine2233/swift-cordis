import Cordis

/// Persists setting values.
@CordisActor
public protocol SettingsStore: AnyObject, Sendable {
    /// The value stored under `key`, if any.
    func value(forKey key: String) -> SettingValue?
    /// Stores `value` under `key`; `nil` removes it.
    func setValue(_ value: SettingValue?, forKey key: String)
}

/// Persists which features the user enabled.
@CordisActor
public protocol EnabledFeaturesStore: AnyObject, Sendable {
    /// The saved set, or `nil` if nothing was ever saved (first launch).
    func enabledFeatures() -> Set<FeatureID>?
    /// Replaces the saved set.
    func setEnabledFeatures(_ features: Set<FeatureID>)
}

/// Everything the plugin system persists, as one object for the composition root.
public typealias PluginStorage = EnabledFeaturesStore & SettingsStore
