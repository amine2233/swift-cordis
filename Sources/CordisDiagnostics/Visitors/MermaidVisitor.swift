import CordisKernel

/// Draws the current dependencies as a Mermaid flowchart.
struct MermaidVisitor: RuntimeVisitor {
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
        let nodes = diagram.nodes.map { node in
            "    \(node.id)[\(quoted(node.label))]:::\(node.style.rawValue)"
        }
        let edges = diagram.edges.map { edge in
            "    \(edge.consumer) \(edge.isRequired ? "-->" : "-.->")|\(quoted(edge.label))| \(edge.provider)"
        }
        let classes = DependencyDiagram.Style.allCases.map { style in
            "    classDef \(style.rawValue) fill:\(style.fill),stroke:\(style.border),color:#000000"
        }
        return (["graph LR"] + nodes + edges + classes).joined(separator: "\n")
    }

    private func quoted(_ text: String) -> String {
        let escaped = text.escaped([
            "#": "#35;", "&": "#38;", "\"": "#34;", "<": "#60;", ">": "#62;", "`": "#96;"
        ])
        return "\"\(escaped)\""
    }
}
