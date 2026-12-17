import Cordis
import Foundation

/// Something a plugin adds to a shared, ordered list for as long as it is loaded.
public protocol Contribution: Sendable {
    var id: FeatureID { get }
    var order: Int { get }
}

/// Identity of one `register` call. A restarted plugin gets a new one.
public struct RegistrationID: Hashable, Sendable {
    private let raw = UUID()

    /// Creates a unique registration identity.
    public init() {}
}

/// A contribution currently in a registry.
public struct Registered<Item: Contribution>: Sendable {
    public let registration: RegistrationID
    public var item: Item

    /// Pairs an item with the registration that added it.
    public init(registration: RegistrationID, item: Item) {
        self.registration = registration
        self.item = item
    }
}

/// Groups several mutations into a single publication.
@CordisActor
public protocol BatchUpdating: AnyObject, Sendable {
    /// Holds back publications until the matching `endUpdates()`. Calls nest.
    func beginUpdates()
    /// Publishes once if something changed since the outermost `beginUpdates()`.
    func endUpdates()
}

/// An observable, ordered list of contributions.
@CordisActor
public protocol ContributionRegistry<Item>: BatchUpdating {
    associatedtype Item: Contribution

    /// The current contributions, sorted by `order`, one per `id`.
    var contributions: [Registered<Item>] { get }

    /// Adds `item` until `unregister` is called with the returned identity.
    func register(_ item: Item) -> RegistrationID

    /// Changes a contribution in place; unknown identities are ignored.
    func update(_ registration: RegistrationID, _ change: (inout Item) -> Void)

    /// Removes a contribution; unknown identities are ignored.
    func unregister(_ registration: RegistrationID)

    /// The current list followed by every later change.
    func updates() -> AsyncStream<[Registered<Item>]>

    /// Ends every stream returned by `updates()`.
    func finish()
}

/// The navigation host. It starts empty: every destination is installed by the plugin that owns it.
public protocol NavigationRegistry: ContributionRegistry where Item == Destination {}

/// The settings screen. Every section is installed by the plugin that owns it.
public protocol SettingsRegistry: ContributionRegistry where Item == SettingsSection {}

/// The features the user can search for and add. Every entry is listed by a plugin.
public protocol FeatureCatalog: ContributionRegistry where Item == FeatureModule {}
