import CordisKernel

/// Draws the current dependencies as a Graphviz DOT digraph.
struct GraphvizVisitor: RuntimeVisitor {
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

    func makeDiagram() -> String {
        let diagram = DependencyDiagram(plugins: plugins, dependencies: dependencies)
        let settings = ["    rankdir=LR;", "    node [shape=box, style=filled];"]
        let nodes = diagram.nodes.map { node in
            "    \(node.id) [label=\(quoted(node.label)), "
                + "fillcolor=\"\(node.style.fill)\", color=\"\(node.style.border)\"];"
        }
        let edges = diagram.edges.map { edge in
            "    \(edge.consumer) -> \(edge.provider) "
                + "[label=\(quoted(edge.label)), style=\(edge.isRequired ? "solid" : "dashed")];"
        }
        return (["digraph {"] + settings + nodes + edges + ["}"]).joined(separator: "\n")
    }

    private func quoted(_ text: String) -> String {
        "\"\(text.escaped(["\\": "\\\\", "\"": "\\\""]))\""
    }
}
