import CordisKernel
import SwiftGraph

/// Directed graph of plugin instances, with edges from consumer to provider.
/// Vertices are indices into `plugins`, because `PluginID` is not `Codable` and names are not unique.
struct DependencyGraph {
    struct Edge: Hashable {
        let consumer: PluginID
        let provider: PluginID
    }

    private let plugins: [PluginID]
    private let requiredEdges: Set<Edge>
    private let graph: UnweightedGraph<Int>

    /// `edges` must not contain duplicates: SwiftGraph would report the same cycle several times.
    init(plugins: [PluginID], edges: [Edge], requiredEdges: Set<Edge>) {
        self.plugins = plugins
        self.requiredEdges = requiredEdges
        self.graph = UnweightedGraph(vertices: Array(plugins.indices))
        let indices = Dictionary(uniqueKeysWithValues: zip(plugins, plugins.indices))
        for edge in edges {
            guard let consumer = indices[edge.consumer],
                  let provider = indices[edge.provider] else { continue }

            graph.addEdge(UnweightedEdge(u: consumer, v: provider, directed: true))
        }
    }

    /// Providers before consumers, or `nil` when the graph is cyclic.
    var topologicalOrder: [PluginID]? {
        graph.topologicalSort()?.reversed().map { plugins[$0] }
    }

    /// Every cycle, without the closing repeat, starting at its earliest registered plugin.
    /// Exponential in the worst case: check `topologicalOrder` first.
    func detectCycles() -> [[PluginID]] {
        graph.detectCycles().map { cycle in cycle.dropLast().map { plugins[$0] } }
    }

    /// Whether `cycle` exists in this graph through required edges only.
    func isRequired(_ cycle: [PluginID]) -> Bool {
        zip(cycle, cycle.dropFirst() + cycle.prefix(1)).allSatisfy { consumer, provider in
            requiredEdges.contains(Edge(consumer: consumer, provider: provider))
        }
    }
}
