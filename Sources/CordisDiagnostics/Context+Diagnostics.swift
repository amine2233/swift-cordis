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

    /// Throws `DiagnosticsValidationFailed` when `diagnose(_:)` reports at least one error.
    ///
    ///     try app.validate()
    ///
    /// Call it yourself, once every expected plugin and provider has been loaded, not after each
    /// `plugin(...)` call. The kernel never calls it, and it never changes the graph.
    ///
    /// Only diagnostics of severity `.error` throw. Warnings do not, including `pendingPlugin`.
    /// A plugin still waiting for a required service that is not available does fail the default scope,
    /// because of the `missingRequiredService` error and not because it is pending.
    public func validate(_ scope: DiagnosticScope = .all) throws {
        let report = diagnose(scope)
        guard report.errors.isEmpty else { throw DiagnosticsValidationFailed(report: report) }
    }
}
