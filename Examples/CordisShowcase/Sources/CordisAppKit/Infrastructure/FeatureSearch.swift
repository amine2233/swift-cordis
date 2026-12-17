import Foundation

extension Sequence<FeatureDescriptor> {
    /// The features whose name, summary or keywords contain every word of `query`, ignoring case
    /// and diacritics; all of them when the query is blank.
    public func matching(_ query: String) -> [FeatureDescriptor] {
        let words = normalized(query).split(whereSeparator: \.isWhitespace)
        return filter { feature in
            let text = normalized(([feature.name, feature.summary] + feature.keywords).joined(separator: " "))
            return words.allSatisfy { text.contains($0) }
        }
    }
}

private func normalized(_ string: String) -> String {
    string.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
}
