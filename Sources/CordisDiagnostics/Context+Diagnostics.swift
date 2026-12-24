import CordisKernel

extension Context {
    /// Which checks `diagnose(_:)` runs.
    public enum DiagnosticScope: Sendable {
        /// Missing services and provider conflicts.
        case dependencies
        /// Dependency cycles. Enumerating them can be expensive on a large cyclic graph.
        case cycles
        /// Missing services that exist in another realm.
        case realms
        /// Pending, failed and halted plugins.
        case status
        /// Every check, in the order above.
        case all

        var visitors: [any DiagnosticVisitor] {
            switch self {
            case .dependencies: [DependencyVisitor()]
            case .cycles: [GraphVisitor()]
            case .realms: [RealmVisitor()]
            case .status: [StatusVisitor()]
            case .all: [DependencyVisitor(), GraphVisitor(), RealmVisitor(), StatusVisitor()]
            }
        }
    }

    /// Explains what is missing or wrong in the whole plugin graph, whichever context it is called on.
    /// Works from one snapshot and never changes the graph.
    ///
    ///     app.diagnose().print()
    public func diagnose(_ scope: DiagnosticScope = .all) -> DiagnosticReport {
        let snapshot = snapshot()
        return DiagnosticReport(
            diagnostics: scope.visitors.flatMap { snapshot.diagnostics(from: $0) },
            plugins: snapshot.plugins
        )
    }

    /// Draws the whole plugin graph, whichever context it is called on: plugins coloured by status, and an
    /// edge from each plugin to the current provider of every service it injects, dashed when optional.
    /// Works from one snapshot and never changes the graph.
    ///
    ///     print(app.dependencyGraph(format: .graphviz))
    public func dependencyGraph(format: GraphFormat = .mermaid) -> String {
        let snapshot = snapshot()
        switch format {
        case .mermaid:
            var visitor = MermaidVisitor()
            snapshot.accept(&visitor)
            return visitor.makeDiagram()
        case .graphviz:
            var visitor = GraphvizVisitor()
            snapshot.accept(&visitor)
            return visitor.makeDiagram()
        }
    }

    /// Counts the plugins, services and dependencies of the whole graph, whichever context it is called on.
    /// Works from one snapshot and never changes the graph.
    public func metrics() -> Metrics {
        var visitor = MetricsVisitor()
        snapshot().accept(&visitor)
        return visitor.makeMetrics()
    }
}
