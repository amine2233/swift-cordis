import CordisKernel

/// How serious a diagnostic is.
public enum DiagnosticSeverity: Sendable {
    /// Worth knowing, nothing to fix.
    case info
    /// The graph works, but probably not as intended.
    case warning
    /// Something in the graph cannot work as declared.
    case error
}

/// The kind of problem a diagnostic reports.
public enum DiagnosticCode: Sendable {
    /// A required service is not available in the plugin's realm.
    case missingRequiredService
    /// An optional service is not available in the plugin's realm.
    case missingOptionalService
    /// Plugins require each other in a cycle.
    case circularDependency
    /// Plugins depend on each other in a cycle that goes through at least one optional injection.
    case potentialCircularDependency
    /// Several plugins, or a plugin and root, claim the same service in the same realm.
    case providerConflict
    /// A missing service exists, or is declared, in another realm.
    case realmMismatch
    /// A plugin is waiting for its required services.
    case pendingPlugin
    /// A plugin's `apply` threw.
    case failedPlugin
    /// A plugin was stopped by restart-loop detection.
    case restartLoop
}

/// One problem found in a plugin graph.
public struct Diagnostic: Equatable, Sendable {
    /// How serious the problem is.
    public let severity: DiagnosticSeverity
    /// The kind of problem.
    public let code: DiagnosticCode
    /// Human-readable explanation naming the plugins involved.
    public let message: String
    /// The affected plugin first, then the other plugins involved, each once.
    /// Root has no `PluginID`, so it only appears in `message`.
    public let plugins: [PluginID]
}
