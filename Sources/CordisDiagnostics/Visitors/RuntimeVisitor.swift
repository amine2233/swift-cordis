import CordisKernel

/// Reads the records of a `RuntimeSnapshot` one by one.
public protocol RuntimeVisitor {
    /// Called once per plugin, in registration order.
    mutating func visit(_ plugin: PluginInfo)
    /// Called once per published service, in provision order, after every plugin.
    mutating func visit(_ slot: SlotInfo)
    /// Called once per injected service, in snapshot order, after every slot.
    mutating func visit(_ dependency: DependencyInfo)
}

extension RuntimeSnapshot {
    /// Visits all plugins, then all slots, then all dependencies, in snapshot order.
    public func accept<V: RuntimeVisitor>(_ visitor: inout V) {
        for plugin in plugins {
            visitor.visit(plugin)
        }
        for slot in slots {
            visitor.visit(slot)
        }
        for dependency in dependencies {
            visitor.visit(dependency)
        }
    }
}
