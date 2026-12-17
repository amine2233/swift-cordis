import Cordis

/// In-memory `ContributionRegistry`, used for destinations, settings sections and the catalog.
@CordisActor
public final class DefaultContributionRegistry<Item: Contribution>: ContributionRegistry {
    private var entries: [Registered<Item>] = []
    private var batchDepth = 0
    private var hasPendingChanges = false
    private let broadcaster = Broadcaster<[Registered<Item>]>([])

    private let isIncluded: @Sendable (Item) -> Bool

    /// Creates an empty registry publishing only the items `isIncluded` accepts.
    public init(where isIncluded: @escaping @Sendable (Item) -> Bool = { _ in true }) {
        self.isIncluded = isIncluded
    }

    public var contributions: [Registered<Item>] {
        // Latest registration wins for a duplicated id; ties on `order` break on the id.
        let unique = Dictionary(
            entries.filter { isIncluded($0.item) }.map { ($0.item.id, $0) },
            uniquingKeysWith: { _, latest in latest }
        )
        return unique.values.sorted {
            ($0.item.order, $0.item.id.rawValue) < ($1.item.order, $1.item.id.rawValue)
        }
    }

    public func register(_ item: Item) -> RegistrationID {
        let registration = RegistrationID()
        entries.append(Registered(registration: registration, item: item))
        publish()
        return registration
    }

    public func update(_ registration: RegistrationID, _ change: (inout Item) -> Void) {
        guard let index = entries.firstIndex(where: { $0.registration == registration }) else { return }

        change(&entries[index].item)
        publish()
    }

    public func unregister(_ registration: RegistrationID) {
        guard let index = entries.firstIndex(where: { $0.registration == registration }) else { return }

        entries.remove(at: index)
        publish()
    }

    public func updates() -> AsyncStream<[Registered<Item>]> {
        broadcaster.subscribe()
    }

    public func finish() {
        broadcaster.finish()
    }

    public func beginUpdates() {
        batchDepth += 1
    }

    public func endUpdates() {
        batchDepth -= 1
        if batchDepth == 0, hasPendingChanges { publish() }
    }

    private func publish() {
        guard batchDepth == 0 else {
            hasPendingChanges = true
            return
        }

        hasPendingChanges = false
        broadcaster.send(contributions)
    }
}

extension DefaultContributionRegistry: NavigationRegistry where Item == Destination {}
extension DefaultContributionRegistry: SettingsRegistry where Item == SettingsSection {}
extension DefaultContributionRegistry: FeatureCatalog where Item == FeatureModule {}
