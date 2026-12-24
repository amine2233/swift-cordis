import CordisKernel

/// A visitor that turns what it saw into diagnostics once the whole snapshot was visited.
protocol DiagnosticVisitor: RuntimeVisitor {
    func makeDiagnostics() -> [Diagnostic]
}

extension RuntimeSnapshot {
    func diagnostics<V: DiagnosticVisitor>(from visitor: V) -> [Diagnostic] {
        var visitor = visitor
        accept(&visitor)
        return visitor.makeDiagnostics()
    }
}

/// A plugin (or root, when `plugin` is `nil`) that declares or currently provides a slot.
struct SlotClaim: Hashable {
    let slot: Slot
    let plugin: PluginID?

    /// Declarations in registration order, then publications in provision order, each claim once.
    static func all(plugins: [PluginInfo], slots: [SlotInfo]) -> [SlotClaim] {
        let declared = plugins.flatMap { plugin in
            plugin.provides.map { SlotClaim(slot: $0, plugin: plugin.id) }
        }
        let published = slots.map { SlotClaim(slot: $0.slot, plugin: $0.provider) }
        return (declared + published).uniqued()
    }
}

extension Slot {
    /// Unlike `description`, always names the realm.
    var label: String {
        "\(service) (realm \(realm))"
    }
}

extension [PluginInfo] {
    func name(of id: PluginID?) -> String {
        guard let id else { return "root" }

        return first { $0.id == id }?.name ?? "unknown plugin"
    }
}

extension Sequence where Element: Hashable {
    /// The elements without duplicates, in order of first appearance.
    func uniqued() -> [Element] {
        var seen: Set<Element> = []
        return filter { seen.insert($0).inserted }
    }
}
