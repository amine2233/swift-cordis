import CordisKernel

/// The result of `Context.diagnose(_:)`.
public struct DiagnosticReport: Sendable {
    /// Every problem found, in a deterministic order.
    public let diagnostics: [Diagnostic]
    /// The plugins of the diagnosed snapshot, in registration order.
    public let plugins: [PluginInfo]

    /// The diagnostics of severity `.error`.
    public var errors: [Diagnostic] {
        diagnostics.filter { $0.severity == .error }
    }

    /// The diagnostics of severity `.warning`.
    public var warnings: [Diagnostic] {
        diagnostics.filter { $0.severity == .warning }
    }

    /// Writes the `ConsoleFormatter` output to stdout, or nothing at all when there are no diagnostics.
    public func print() {
        let output = ConsoleFormatter().format(self)
        guard !output.isEmpty else { return }

        Swift.print(output)
    }
}
