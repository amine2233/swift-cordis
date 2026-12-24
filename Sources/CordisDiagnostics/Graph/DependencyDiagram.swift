import CordisKernel

/// What a diagram of the current dependencies shows, whatever the output syntax.
struct DependencyDiagram {
    /// Raw values are the status names in labels and the Mermaid class names.
    enum Style: String, CaseIterable {
        case pending
        case loading
        case active
        case failed
        case disposed
        /// Root, when it provides a service.
        case external
        /// A service that is not available.
        case missing

        init(_ status: Fork.Status) {
            self =
                switch status {
                case .pending: .pending
                case .loading: .loading
                case .active: .active
                case .failed: .failed
                case .disposed: .disposed
                }
        }

        var fill: String {
            switch self {
            case .pending: "#fef08a"
            case .loading: "#bfdbfe"
            case .active: "#bbf7d0"
            case .failed: "#fecaca"
            case .disposed: "#e5e7eb"
            case .external, .missing: "#ffffff"
            }
        }

        var border: String {
            switch self {
            case .pending: "#a16207"
            case .loading: "#1d4ed8"
            case .active: "#15803d"
            case .failed, .missing: "#b91c1c"
            case .disposed, .external: "#4b5563"
            }
        }
    }

    struct Node {
        let id: String
        let label: String
        let style: Style
    }

    struct Edge {
        let consumer: String
        let provider: String
        let label: String
        let isRequired: Bool
    }

    /// Plugins in registration order, then root, then missing services in order of first appearance.
    let nodes: [Node]
    /// One edge per dependency, in snapshot order.
    let edges: [Edge]

    init(plugins: [PluginInfo], dependencies: [DependencyInfo]) {
        let pluginNodes = plugins.enumerated().map { index, plugin in
            let style = Style(plugin.status)
            return Node(id: "p\(index)", label: "\(plugin.name) (\(style.rawValue))", style: style)
        }
        let rootNode = Node(id: "root", label: "root", style: .external)
        let isRootUsed = dependencies.contains { $0.isAvailable && $0.provider == nil }
        let missingSlots = dependencies.filter { !$0.isAvailable }.map(\.slot).uniqued()
        let missingNodes = missingSlots.enumerated().map { index, slot in
            Node(id: "m\(index)", label: "missing: \(slot.label)", style: .missing)
        }
        self.nodes = pluginNodes + (isRootUsed ? [rootNode] : []) + missingNodes

        let pluginIDs = Dictionary(uniqueKeysWithValues: zip(plugins.map(\.id), pluginNodes.map(\.id)))
        let missingIDs = Dictionary(uniqueKeysWithValues: zip(missingSlots, missingNodes.map(\.id)))
        self.edges = dependencies.compactMap { dependency in
            let provider =
                if dependency.isAvailable {
                    dependency.provider.map { pluginIDs[$0] } ?? rootNode.id
                } else {
                    missingIDs[dependency.slot]
                }
            guard let consumer = pluginIDs[dependency.plugin], let provider else { return nil }

            return Edge(
                consumer: consumer,
                provider: provider,
                label: dependency.slot.label,
                isRequired: dependency.isRequired
            )
        }
    }
}

extension String {
    /// On one line, with each scalar in `replacements` replaced once.
    /// Works on scalars because a quote followed by a combining mark is not the `Character` `"`.
    func escaped(_ replacements: [Unicode.Scalar: String]) -> String {
        let singleLine = String(map { $0.isNewline ? " " : $0 })
        return singleLine.unicodeScalars.map { replacements[$0] ?? String($0) }.joined()
    }
}
