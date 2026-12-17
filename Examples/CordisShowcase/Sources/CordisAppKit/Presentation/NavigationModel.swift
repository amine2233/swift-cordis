import Observation

/// A destination ready to be displayed.
@MainActor
public struct NavigationItem: Identifiable {
    public let id: FeatureID
    /// Changes when the plugin restarts, so views can drop their state.
    public let registration: RegistrationID
    public let title: String
    public let systemImage: String
    public let section: NavigationSection?
    public let isSearch: Bool
    public internal(set) var badge: Int?
    public let screen: any DestinationScreen
}

/// The destinations of one section.
@MainActor
public struct NavigationGroup: Identifiable {
    public let section: NavigationSection
    public let items: [NavigationItem]

    public nonisolated var id: String {
        section.id
    }
}

/// Mirrors the `NavigationRegistry` on the main actor. It has no destination of its own.
@MainActor
@Observable
public final class NavigationModel {
    /// The installed destinations, in order.
    public private(set) var items: [NavigationItem] = []
    /// The identity of the selected destination.
    public var selection: FeatureID?
    private let registry: any NavigationRegistry

    /// Creates a model of `registry`.
    public init(registry: any NavigationRegistry) {
        self.registry = registry
    }

    /// The sections that have destinations, in order.
    public var groups: [NavigationGroup] {
        let sections = Set(items.compactMap(\.section)).sorted { $0.order < $1.order }
        return sections.map { section in
            NavigationGroup(section: section, items: items.filter { $0.section == section })
        }
    }

    /// The destinations outside any section.
    public var ungroupedItems: [NavigationItem] {
        items.filter { $0.section == nil }
    }

    /// The selected destination, if any.
    public var selectedItem: NavigationItem? {
        items.first { $0.id == selection }
    }

    /// Follows the registry until cancelled or the app shuts down.
    public func observe() async {
        for await contributions in await registry.updates() {
            apply(contributions)
        }
    }

    private func apply(_ contributions: [Registered<Destination>]) {
        let existing = Dictionary(uniqueKeysWithValues: items.map { ($0.registration, $0) })
        items = contributions.map { contribution in
            if var item = existing[contribution.registration] {
                item.badge = contribution.item.badge
                return item
            }
            let destination = contribution.item
            return NavigationItem(
                id: destination.id,
                registration: contribution.registration,
                title: destination.title,
                systemImage: destination.systemImage,
                section: destination.section,
                isSearch: destination.isSearch,
                badge: destination.badge,
                screen: destination.makeScreen()
            )
        }
        if !items.contains(where: { $0.id == selection }) {
            selection = items.first?.id
        }
    }
}
