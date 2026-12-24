import CordisKernel

/// Reports dependency cycles, both declared and currently running.
struct GraphVisitor: DiagnosticVisitor {
    private var plugins: [PluginInfo] = []
    private var dependencies: [DependencyInfo] = []

    init() {}

    mutating func visit(_ plugin: PluginInfo) {
        plugins.append(plugin)
    }

    mutating func visit(_ slot: SlotInfo) {}

    mutating func visit(_ dependency: DependencyInfo) {
        dependencies.append(dependency)
    }

    func makeDiagnostics() -> [Diagnostic] {
        let builder = DependencyGraphBuilder(plugins: plugins, dependencies: dependencies)
        // Enumerating cycles is expensive, so acyclic graphs are ruled out first.
        let cyclicGraphs = [builder.declaredGraph(), builder.runtimeGraph()]
            .filter { $0.topologicalOrder == nil }
        return cyclicGraphs
            .flatMap { $0.detectCycles() }
            .uniqued()
            .map { cycle in
                diagnostic(for: cycle, isRequired: cyclicGraphs.contains { $0.isRequired(cycle) })
            }
    }

    private func diagnostic(for cycle: [PluginID], isRequired: Bool) -> Diagnostic {
        let chain = (cycle + cycle.prefix(1)).map { plugins.name(of: $0) }.joined(separator: " → ")
        return Diagnostic(
            severity: isRequired ? .error : .warning,
            code: isRequired ? .circularDependency : .potentialCircularDependency,
            message: isRequired ? chain : "\(chain) (through an optional service)",
            plugins: cycle
        )
    }
}
