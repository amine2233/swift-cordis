import Cordis
import Foundation

/// `PluginStorage` backed by `UserDefaults`.
@CordisActor
public final class UserDefaultsPluginStorage: PluginStorage {
    private let defaults: UserDefaults
    private let enabledKey = "cordisappkit.enabledFeatures"

    /// Creates a storage in the given suite, or in the standard one.
    public init(suiteName: String? = nil) {
        self.defaults = suiteName.flatMap(UserDefaults.init(suiteName:)) ?? .standard
    }

    public func value(forKey key: String) -> SettingValue? {
        decode(SettingValue.self, forKey: "cordisappkit.setting.\(key)")
    }

    public func setValue(_ value: SettingValue?, forKey key: String) {
        encode(value, forKey: "cordisappkit.setting.\(key)")
    }

    public func enabledFeatures() -> Set<FeatureID>? {
        decode(Set<FeatureID>.self, forKey: enabledKey)
    }

    public func setEnabledFeatures(_ features: Set<FeatureID>) {
        encode(features, forKey: enabledKey)
    }

    private func decode<T: Decodable>(_ type: T.Type, forKey key: String) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    private func encode(_ value: (some Encodable)?, forKey key: String) {
        guard let value, let data = try? JSONEncoder().encode(value) else {
            defaults.removeObject(forKey: key)
            return
        }

        defaults.set(data, forKey: key)
    }
}
