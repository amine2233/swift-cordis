/// Stable identity of a feature. Also identifies the destination and settings section it installs.
public struct FeatureID: Hashable, Sendable, Codable, ExpressibleByStringLiteral, CustomStringConvertible {
    /// The persisted string.
    public let rawValue: String

    /// Creates an identifier from its persisted string.
    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    public init(stringLiteral value: String) {
        self.init(value)
    }

    public var description: String {
        rawValue
    }
}

/// What the catalog knows about a feature before it is loaded.
public struct FeatureDescriptor: Identifiable, Hashable, Sendable {
    public let id: FeatureID
    public let name: String
    public let summary: String
    public let keywords: [String]
    public let systemImage: String
    /// Position of the feature's destination and settings section.
    public let order: Int
    /// Features whose services this one needs; shown to the user, enforced by `Inject`.
    public let requirements: [FeatureID]
    public let isEnabledByDefault: Bool
    /// Where the feature's destination is shown.
    public let platforms: Set<HostPlatform>

    /// Creates a catalog entry.
    public init(
        id: FeatureID,
        name: String,
        summary: String,
        keywords: [String],
        systemImage: String,
        order: Int,
        requirements: [FeatureID] = [],
        isEnabledByDefault: Bool = false,
        platforms: Set<HostPlatform> = HostPlatform.all
    ) {
        self.id = id
        self.name = name
        self.summary = summary
        self.keywords = keywords
        self.systemImage = systemImage
        self.order = order
        self.requirements = requirements
        self.isEnabledByDefault = isEnabledByDefault
        self.platforms = platforms
    }
}
