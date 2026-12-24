/// The text syntax `Context.dependencyGraph(format:)` returns.
public enum GraphFormat: Sendable {
    /// A Mermaid flowchart, which GitHub renders in Markdown.
    case mermaid
    /// A Graphviz DOT digraph, for `dot` and similar tools.
    case graphviz
}
