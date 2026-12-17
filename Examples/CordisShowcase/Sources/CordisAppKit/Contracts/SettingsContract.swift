/// A persisted setting value.
public enum SettingValue: Hashable, Sendable, Codable {
    case bool(Bool)
    case int(Int)
    case string(String)

    /// The boolean payload, or `false` for another kind.
    public var boolValue: Bool {
        if case let .bool(value) = self { value } else { false }
    }

    /// The integer payload, or `0` for another kind.
    public var intValue: Int {
        if case let .int(value) = self { value } else { 0 }
    }

    /// The string payload, or an empty string for another kind.
    public var stringValue: String {
        if case let .string(value) = self { value } else { "" }
    }
}

/// Description of one setting: enough for any UI to render an editor for it.
public struct SettingField: Identifiable, Hashable, Sendable {
    /// The kind of editor.
    public enum Control: Hashable, Sendable {
        case toggle
        case text
        case choice([String])
        case stepper(ClosedRange<Int>)
    }

    public let id: String
    public let title: String
    public let control: Control
    public let defaultValue: SettingValue

    /// An on/off setting.
    public static func toggle(_ id: String, title: String, default value: Bool) -> Self {
        Self(id: id, title: title, control: .toggle, defaultValue: .bool(value))
    }

    /// A free text setting.
    public static func text(_ id: String, title: String, default value: String) -> Self {
        Self(id: id, title: title, control: .text, defaultValue: .string(value))
    }

    /// A pick-one-of setting.
    public static func choice(_ id: String, title: String, options: [String], default value: String) -> Self {
        Self(id: id, title: title, control: .choice(options), defaultValue: .string(value))
    }

    /// A bounded integer setting.
    public static func stepper(
        _ id: String,
        title: String,
        range: ClosedRange<Int>,
        default value: Int
    ) -> Self {
        Self(id: id, title: title, control: .stepper(range), defaultValue: .int(value))
    }

    /// Whether `value` has the right kind and lies in the allowed domain.
    public func accepts(_ value: SettingValue) -> Bool {
        switch (control, value) {
        case (.toggle, .bool), (.text, .string): true
        case let (.choice(options), .string(string)): options.contains(string)
        case let (.stepper(range), .int(int)): range.contains(int)
        default: false
        }
    }
}

/// The values of one feature's settings. Reading always yields a value the field accepts.
public struct SettingsValues: Hashable, Sendable {
    private var storage: [String: SettingValue]

    /// Creates a set of values keyed by field id.
    public init(_ storage: [String: SettingValue] = [:]) {
        self.storage = storage
    }

    /// The stored value of `field`, or its default when absent or no longer valid.
    public subscript(field: SettingField) -> SettingValue {
        get {
            guard let value = storage[field.id], field.accepts(value) else { return field.defaultValue }

            return value
        }
        set { storage[field.id] = newValue }
    }
}

/// The settings a feature contributes to the settings screen.
public struct SettingsSection: Contribution {
    public let id: FeatureID
    public let title: String
    public let order: Int
    public let fields: [SettingField]

    /// Creates the section of the feature described by `descriptor`.
    public init(_ descriptor: FeatureDescriptor, fields: [SettingField]) {
        self.id = descriptor.id
        self.title = descriptor.name
        self.order = descriptor.order
        self.fields = fields
    }
}
