import Cordis

/// Where a feature is in its lifecycle, as the user sees it.
public enum FeatureStatus: Hashable, Sendable {
    case disabled
    /// Enabled, waiting for a service another plugin provides.
    case pending
    case loading
    case active
    case failed(String)
}

/// A snapshot of one feature.
public struct FeatureState: Identifiable, Hashable, Sendable {
    public let id: FeatureID
    public let status: FeatureStatus
    public let values: SettingsValues

    /// Whether the user added the feature, whatever its current status.
    public var isEnabled: Bool {
        status != .disabled
    }
}

/// Result of changing a setting.
public enum SettingChangeOutcome: Hashable, Sendable {
    /// Saved, and the plugin was restarted with the new configuration.
    case applied
    /// Saved; the running plugin already had this configuration.
    case unchanged
    /// Saved; the feature is not loaded.
    case saved
    /// Not saved, and the running plugin was left untouched.
    case rejected(String)
}

/// Errors of `PluginManager`.
public enum PluginManagerError: Error, Equatable {
    case unknownFeature(FeatureID)
}

/// Loads, unloads and reconfigures features, and remembers the user's choices.
///
/// Operations run one at a time in call order. Do not call them from a plugin's `apply` or teardown:
/// they would wait for the operation that is running them.
@CordisActor
public protocol PluginManager: AnyObject, Sendable {
    /// One state per listed feature.
    var states: [FeatureState] { get }

    /// The current states followed by every later change.
    func updates() -> AsyncStream<[FeatureState]>

    /// Loads the persisted set of features, or the defaults on first launch.
    func restore() async

    /// Loads a feature and remembers it.
    func enable(_ id: FeatureID) async throws

    /// Unloads a feature; everything it registered is rolled back.
    func disable(_ id: FeatureID) async

    /// Validates, saves and hot-applies one setting.
    @discardableResult
    func setValue(_ value: SettingValue, forField field: String, of id: FeatureID) async
        -> SettingChangeOutcome

    /// Goes back to the default settings, e.g. to recover a failed plugin.
    func resetSettings(of id: FeatureID) async

    /// Ends every stream returned by `updates()`.
    func finish()
}
