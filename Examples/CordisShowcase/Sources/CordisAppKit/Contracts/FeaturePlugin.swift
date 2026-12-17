import Cordis

/// The typed configuration of a feature, built from its persisted settings.
public protocol FeatureConfiguration: Equatable, Sendable {
    /// The settings the feature exposes.
    static var fields: [SettingField] { get }
    /// Builds the typed configuration.
    init(values: SettingsValues)
}

/// A Cordis plugin that the catalog can offer to the user.
@CordisActor
public protocol FeaturePlugin: Plugin, SendableMetatype where Config: FeatureConfiguration {
    /// The catalog entry.
    nonisolated static var descriptor: FeatureDescriptor { get }
}

/// A loaded feature, with its plugin type erased.
@CordisActor
protocol FeatureHandle: Sendable {
    var status: Fork.Status { get }
    func update(_ values: SettingsValues) async -> UpdateOutcome
    func dispose() async
}

private struct PluginFeatureHandle<P: FeaturePlugin>: FeatureHandle {
    let handle: PluginHandle<P>

    var status: Fork.Status {
        handle.status
    }

    func update(_ values: SettingsValues) async -> UpdateOutcome {
        await handle.update(P.Config(values: values))
    }

    func dispose() async {
        await handle.dispose()
    }
}

/// A `FeaturePlugin` with its type erased: one catalog entry, loadable into the context that listed it.
public struct FeatureModule: Contribution {
    public let descriptor: FeatureDescriptor
    public let fields: [SettingField]
    let validate: @CordisActor @Sendable (SettingsValues) throws -> Void
    let load: @CordisActor @Sendable (SettingsValues) async -> any FeatureHandle

    public var id: FeatureID {
        descriptor.id
    }

    public var order: Int {
        descriptor.order
    }

    /// Wraps `plugin`, to be loaded into `context`.
    @CordisActor
    public init<P: FeaturePlugin>(_: P.Type, in context: Context) {
        self.descriptor = P.descriptor
        self.fields = P.Config.fields
        self.validate = { values in try P.validate(config: P.Config(values: values)) }
        self.load = { values in
            await PluginFeatureHandle(handle: context.plugin(P.self, P.Config(values: values)))
        }
    }
}

/// The part of a feature that is always loaded: it puts the feature in the catalog.
public enum CatalogListing<F: FeaturePlugin>: Plugin {
    public static var name: String {
        "Listing(\(F.descriptor.id))"
    }

    public static var inject: Inject {
        Inject(required: [FeatureCatalogKey.self])
    }

    public static func apply(_ ctx: Context, config: Void) async throws {
        try await ctx.listFeature(F.self)
    }
}

/// A plugin that ships with the app. The composition root loads it without knowing what it does.
public struct BundledPlugin: Sendable {
    let load: @CordisActor @Sendable (Context) async throws -> Void

    /// Bundles custom wiring, typically providing the adapters a set of features needs.
    public init(_ load: @escaping @CordisActor @Sendable (Context) async throws -> Void) {
        self.load = load
    }

    /// Bundles a plugin that needs no configuration.
    public init<P: Plugin & SendableMetatype>(_: P.Type) where P.Config == Void {
        self.load = { context in await context.plugin(P.self) }
    }

    /// Bundles a feature the user can add: only its catalog listing is loaded at launch.
    public static func feature<F: FeaturePlugin>(_: F.Type) -> Self {
        Self(CatalogListing<F>.self)
    }
}
