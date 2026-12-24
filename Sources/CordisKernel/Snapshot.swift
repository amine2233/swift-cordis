/// Opaque identity of a plugin application within one snapshot-able graph.
public struct PluginID: Hashable, Sendable {
    let raw: ForkID

    init(_ raw: ForkID) {
        self.raw = raw
    }
}

/// Provisional record shape: may change before it is declared stable.
public struct PluginInfo: Sendable {
    public let id: PluginID
    public let name: String
    public let status: Fork.Status
    public let parent: PluginID?
    /// Services declared by `Plugin.provides`, in the realms of the context the plugin was loaded in.
    public let provides: [Slot]
    /// Whether the plugin was stopped by restart-loop detection (see `RestartLoopDetected`).
    public let isHalted: Bool
}

/// Provisional record shape: may change before it is declared stable.
public struct SlotInfo: Sendable {
    public let service: String
    public let realm: String
    public let provider: PluginID?
    public let generation: Int
    /// Typed address of the service; `service` and `realm` are its printable parts.
    public let slot: Slot
}

/// One injected service of one plugin. Provisional record shape: may change before it is declared stable.
public struct DependencyInfo: Sendable {
    /// The plugin that injects the service.
    public let plugin: PluginID
    /// The injected service, in the realm the plugin resolves it to.
    public let slot: Slot
    public let isRequired: Bool
    public let isAvailable: Bool
    /// The providing plugin; `nil` when the service is unavailable or provided by root.
    public let provider: PluginID?
}

/// Read-only, immutable copy of the graph. Provisional record shape.
/// Plugins are in registration order; slots are in provision order (ascending generation).
/// Dependencies follow plugin order, required before optional, then declaration order.
public struct RuntimeSnapshot: Sendable {
    public let plugins: [PluginInfo]
    public let slots: [SlotInfo]
    public let dependencies: [DependencyInfo]
}
