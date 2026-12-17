import Observation

/// A catalog entry with its live state.
public struct FeatureItem: Identifiable, Hashable, Sendable {
    public let descriptor: FeatureDescriptor
    public let status: FeatureStatus
    /// Display names of the features this one needs.
    public let requirementNames: [String]

    public var id: FeatureID {
        descriptor.id
    }

    /// Whether the user added the feature.
    public var isEnabled: Bool {
        status != .disabled
    }
}

/// The listed features and their statuses: shared by the search and the plugin manager.
@MainActor
@Observable
public final class FeaturesModel {
    /// The search field.
    public var query = ""
    private var descriptors: [FeatureDescriptor] = []
    private var statuses: [FeatureID: FeatureStatus] = [:]
    private let catalog: any FeatureCatalog
    private let manager: any PluginManager

    /// Creates a model of `catalog` and `manager`.
    public init(catalog: any FeatureCatalog, manager: any PluginManager) {
        self.catalog = catalog
        self.manager = manager
    }

    /// Every listed feature.
    public var items: [FeatureItem] {
        descriptors.map(item)
    }

    /// The features matching `query`.
    public var searchResults: [FeatureItem] {
        descriptors.matching(query).map(item)
    }

    /// Follows the catalog and the manager until cancelled or the app shuts down.
    public func observe() async {
        async let catalog: Void = observeCatalog()
        async let statuses: Void = observeStatuses()
        _ = await (catalog, statuses)
    }

    /// Enables or disables a feature.
    public func setEnabled(_ isEnabled: Bool, for id: FeatureID) async {
        if isEnabled {
            // Ids come from the catalog, so `unknownFeature` means it was just unlisted: nothing to do.
            try? await manager.enable(id)
        } else {
            await manager.disable(id)
        }
    }

    /// Restores a feature's default settings.
    public func resetSettings(of id: FeatureID) async {
        await manager.resetSettings(of: id)
    }

    private func observeCatalog() async {
        for await contributions in await catalog.updates() {
            descriptors = contributions.map(\.item.descriptor)
        }
    }

    private func observeStatuses() async {
        for await states in await manager.updates() {
            statuses = Dictionary(uniqueKeysWithValues: states.map { ($0.id, $0.status) })
        }
    }

    private func item(_ descriptor: FeatureDescriptor) -> FeatureItem {
        FeatureItem(
            descriptor: descriptor,
            status: statuses[descriptor.id] ?? .disabled,
            requirementNames: descriptor.requirements.compactMap { id in
                descriptors.first { $0.id == id }?.name
            }
        )
    }
}

/// Screen installed by `SearchPlugin`.
@MainActor
public final class SearchScreenModel: DestinationScreen {
    public let features: FeaturesModel

    /// Creates the screen.
    public init(features: FeaturesModel) {
        self.features = features
    }
}

/// Screen installed by `PluginManagerScreenPlugin`.
@MainActor
public final class PluginManagerScreenModel: DestinationScreen {
    public let features: FeaturesModel

    /// Creates the screen.
    public init(features: FeaturesModel) {
        self.features = features
    }
}
