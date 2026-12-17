#if canImport(SwiftUI)
import CordisAppKit
import SwiftUI

/// The SwiftUI side of a `DestinationScreen`. A new feature adds a conformance, not a `switch` case.
@MainActor
public protocol ViewProviding: DestinationScreen {
    associatedtype Body: View
    /// The view of this screen.
    @ViewBuilder
    func makeView() -> Body
}

extension ViewProviding {
    /// Type erasure that works through `any ViewProviding`.
    fileprivate var erasedView: AnyView {
        AnyView(makeView())
    }
}

extension SearchScreenModel: ViewProviding {
    public func makeView() -> some View {
        FeatureSearchView(model: features)
    }
}

extension PluginManagerScreenModel: ViewProviding {
    public func makeView() -> some View {
        PluginManagerView(model: features)
    }
}

extension SettingsModel: ViewProviding {
    public func makeView() -> some View {
        SettingsScreen(model: self)
    }
}

struct DestinationView: View {
    let item: NavigationItem

    var body: some View {
        NavigationStack {
            Group {
                if let provider = item.screen as? any ViewProviding {
                    provider.erasedView
                } else {
                    ContentUnavailableView("No view for this feature", systemImage: "questionmark.square")
                }
            }
            .navigationTitle(item.title)
        }
        // A restarted plugin has a new screen model: drop the old view state and tasks.
        .id(item.registration)
    }
}
#endif
