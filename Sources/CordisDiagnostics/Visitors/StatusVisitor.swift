import CordisKernel

/// Reports plugins that are not running, with the reason.
struct StatusVisitor: DiagnosticVisitor {
    private var plugins: [PluginInfo] = []
    private var missing: [PluginID: [Slot]] = [:]

    init() {}

    mutating func visit(_ plugin: PluginInfo) {
        plugins.append(plugin)
    }

    mutating func visit(_ slot: SlotInfo) {}

    mutating func visit(_ dependency: DependencyInfo) {
        guard dependency.isRequired, !dependency.isAvailable else { return }

        missing[dependency.plugin, default: []].append(dependency.slot)
    }

    func makeDiagnostics() -> [Diagnostic] {
        plugins.compactMap { plugin in
            switch plugin.status {
            case .pending:
                Diagnostic(
                    severity: .warning,
                    code: .pendingPlugin,
                    message: pendingMessage(for: plugin),
                    plugins: [plugin.id]
                )
            case let .failed(reason):
                Diagnostic(
                    severity: .error,
                    code: plugin.isHalted ? .restartLoop : .failedPlugin,
                    message: "\(plugin.name) \(plugin.isHalted ? "was halted" : "failed"): \(reason)",
                    plugins: [plugin.id]
                )
            case .loading, .active, .disposed:
                nil
            }
        }
    }

    private func pendingMessage(for plugin: PluginInfo) -> String {
        // Possible when diagnosing from an event handler, before the plugin reacted to a change.
        guard let slots = missing[plugin.id] else { return "\(plugin.name) has not started yet" }

        return "\(plugin.name) is waiting for \(slots.map(\.label).joined(separator: ", "))"
    }
}
