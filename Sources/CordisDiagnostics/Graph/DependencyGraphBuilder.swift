import CordisKernel

/// Builds the two dependency graphs of a snapshot.
struct DependencyGraphBuilder {
    let plugins: [PluginInfo]
    let dependencies: [DependencyInfo]

    /// What plugins declare (`inject` against `provides`), whatever their status.
    func declaredGraph() -> DependencyGraph {
        var providers: [Slot: [PluginID]] = [:]
        for plugin in plugins {
            for slot in plugin.provides {
                providers[slot, default: []].append(plugin.id)
            }
        }
        return graph { providers[$0.slot] ?? [] }
    }

    /// Who currently provides what to whom.
    func runtimeGraph() -> DependencyGraph {
        graph { dependency in dependency.provider.map { [$0] } ?? [] }
    }

    private func graph(providersOf: (DependencyInfo) -> [PluginID]) -> DependencyGraph {
        var edges: [DependencyGraph.Edge] = []
        var requiredEdges: Set<DependencyGraph.Edge> = []
        for dependency in dependencies {
            for provider in providersOf(dependency) {
                // The kernel ignores a plugin's optional dependency on its own service.
                guard dependency.isRequired || provider != dependency.plugin else { continue }

                let edge = DependencyGraph.Edge(consumer: dependency.plugin, provider: provider)
                edges.append(edge)
                if dependency.isRequired { requiredEdges.insert(edge) }
            }
        }
        return DependencyGraph(
            plugins: plugins.map(\.id),
            edges: edges.uniqued(),
            requiredEdges: requiredEdges
        )
    }
}
