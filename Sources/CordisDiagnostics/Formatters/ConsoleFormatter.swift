/// Plain-text output for a terminal: a summary, the active plugins, then one section per diagnostic code.
/// A report without diagnostics gives an empty string.
public struct ConsoleFormatter: DiagnosticFormatter {
    /// Creates a console formatter.
    public init() {}

    /// Returns the sections separated by blank lines, without a trailing newline.
    public func format(_ report: DiagnosticReport) -> String {
        guard !report.diagnostics.isEmpty else { return "" }

        let errors = count(report.errors.count, "error")
        let warnings = count(report.warnings.count, "warning")
        var sections = ["Cordis diagnostics: \(errors), \(warnings)"]

        let active = report.plugins.filter { $0.status == .active }.map(\.name)
        if !active.isEmpty { sections.append(section("Active plugins", active)) }

        for code in report.diagnostics.map(\.code).uniqued() {
            let lines = report.diagnostics
                .filter { $0.code == code }
                .map { "\($0.severity): \($0.message)" }
            sections.append(section(title(for: code), lines))
        }
        return sections.joined(separator: "\n\n")
    }

    private func count(_ value: Int, _ noun: String) -> String {
        "\(value) \(noun)\(value == 1 ? "" : "s")"
    }

    private func section(_ title: String, _ lines: [String]) -> String {
        ([title] + lines.map { "  - \($0)" }).joined(separator: "\n")
    }

    private func title(for code: DiagnosticCode) -> String {
        switch code {
        case .missingRequiredService: "Missing required services"
        case .missingOptionalService: "Missing optional services"
        case .circularDependency: "Circular dependencies"
        case .potentialCircularDependency: "Potential circular dependencies"
        case .providerConflict: "Provider conflicts"
        case .realmMismatch: "Realm mismatches"
        case .pendingPlugin: "Pending plugins"
        case .failedPlugin: "Failed plugins"
        case .restartLoop: "Restart loops"
        }
    }
}
