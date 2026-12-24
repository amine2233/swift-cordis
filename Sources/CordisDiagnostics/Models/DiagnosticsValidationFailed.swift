/// Thrown by `Context.validate(_:)` when the graph has at least one diagnostic of severity `.error`.
public struct DiagnosticsValidationFailed: Error, CustomStringConvertible, Sendable {
    /// The full report of the validated scope, warnings included.
    public let report: DiagnosticReport

    /// The `ConsoleFormatter` output for `report`.
    public var description: String {
        ConsoleFormatter().format(report)
    }
}
