/// Turns a report into text.
public protocol DiagnosticFormatter {
    /// Returns the text for `report`.
    func format(_ report: DiagnosticReport) -> String
}
