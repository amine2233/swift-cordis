import Cordis
import CordisAppKit
import Observation

/// Screen of the Inspector destination: a read-only look at the live plugin graph.
@MainActor
@Observable
public final class InspectorScreenModel: DestinationScreen {
    /// One plugin of the graph.
    public struct Row: Identifiable, Sendable {
        public let id: PluginID
        public let name: String
        public let status: String
    }

    public private(set) var plugins: [Row] = []
    public private(set) var services: [String] = []
    private let context: Context

    init(context: Context) {
        self.context = context
    }

    /// Takes a new snapshot of the graph.
    public func refresh() async {
        let snapshot = await context.snapshot()
        plugins = snapshot.plugins
            .map { Row(id: $0.id, name: $0.name, status: String(describing: $0.status)) }
        services = snapshot.slots.map(\.service)
    }
}

/// A Mac-only feature: it loads everywhere, but the host shows its destination only on the Mac.
public enum InspectorFeature: FeaturePlugin {
    /// The inspector has no settings.
    public struct Config: FeatureConfiguration {
        public static var fields: [SettingField] {
            []
        }

        public init(values: SettingsValues) {}
    }

    public nonisolated static let descriptor = FeatureDescriptor(
        id: "inspector",
        name: "Inspector",
        summary: "The live plugin graph",
        keywords: ["debug", "snapshot", "developer"],
        systemImage: "point.3.connected.trianglepath.dotted",
        order: 50,
        platforms: [.mac]
    )

    public static let inject = Inject(required: [NavigationKey.self])

    public static func apply(_ ctx: Context, config: Config) async throws {
        try await ctx.installDestination(Destination(descriptor) { InspectorScreenModel(context: ctx) })
    }
}
