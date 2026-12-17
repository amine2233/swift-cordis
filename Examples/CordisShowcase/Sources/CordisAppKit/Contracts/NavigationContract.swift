/// The kind of device the app runs on. Injected at launch, so the core stays platform-neutral.
public enum HostPlatform: Hashable, Sendable, CaseIterable {
    case phone
    case pad
    case mac

    /// Every platform.
    public static let all = Set(allCases)
}

/// A titled group of destinations, shown as a sidebar section on iPad and Mac.
public struct NavigationSection: Hashable, Sendable {
    public let id: String
    public let title: String
    public let order: Int

    /// Creates a section.
    public init(id: String, title: String, order: Int) {
        self.id = id
        self.title = title
        self.order = order
    }

    /// Where features go by default.
    public static let features = NavigationSection(id: "features", title: "Features", order: 0)
    /// The app's own screens.
    public static let app = NavigationSection(id: "app", title: "App", order: 100)
}

/// The presentation model behind a destination. A UI layer decides how to render each concrete type,
/// which keeps this module free of any UI framework.
@MainActor
public protocol DestinationScreen: AnyObject, Sendable {}

/// A place the user can navigate to, installed by a plugin. A UI layer renders it as a tab,
/// a sidebar row, or whatever the platform calls for.
public struct Destination: Contribution {
    public let id: FeatureID
    public let title: String
    public let systemImage: String
    public let order: Int
    /// `nil` keeps it outside any section.
    public let section: NavigationSection?
    /// Whether the UI should give it the platform's search treatment.
    public let isSearch: Bool
    /// Where it is shown; the host skips it elsewhere.
    public let platforms: Set<HostPlatform>
    /// A count shown on the destination, updated through `InstalledDestination`.
    public var badge: Int?
    /// Builds the screen. Called once per registration, on the main actor.
    public let makeScreen: @MainActor @Sendable () -> any DestinationScreen

    /// Creates a destination.
    public init(
        id: FeatureID,
        title: String,
        systemImage: String,
        order: Int,
        section: NavigationSection? = .features,
        isSearch: Bool = false,
        platforms: Set<HostPlatform> = HostPlatform.all,
        makeScreen: @escaping @MainActor @Sendable () -> any DestinationScreen
    ) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.order = order
        self.section = section
        self.isSearch = isSearch
        self.platforms = platforms
        self.makeScreen = makeScreen
    }

    /// Creates the destination of the feature described by `descriptor`.
    public init(
        _ descriptor: FeatureDescriptor,
        section: NavigationSection? = .features,
        makeScreen: @escaping @MainActor @Sendable () -> any DestinationScreen
    ) {
        self.init(
            id: descriptor.id,
            title: descriptor.name,
            systemImage: descriptor.systemImage,
            order: descriptor.order,
            section: section,
            platforms: descriptor.platforms,
            makeScreen: makeScreen
        )
    }
}
