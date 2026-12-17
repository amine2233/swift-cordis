#if canImport(SwiftUI)
import CordisAppKit
import SwiftUI

/// The whole app: put it in a `WindowGroup`.
public struct PluggableAppView: View {
    private let session: PluggableAppSession

    /// Creates the root view of `session`.
    public init(session: PluggableAppSession) {
        self.session = session
    }

    public var body: some View {
        SessionGate(session: session) { navigation, _ in
            NavigationHostView(model: navigation)
        }
    }
}

/// The content of the macOS Settings window, built from the sections plugins installed.
public struct PluggableAppSettingsView: View {
    private let session: PluggableAppSession

    /// Creates the settings window of `session`.
    public init(session: PluggableAppSession) {
        self.session = session
    }

    public var body: some View {
        SessionGate(session: session) { _, settings in
            SettingsScreen(model: settings)
        }
        .frame(minWidth: 420, minHeight: 360)
    }
}

/// Renders what plugins installed, and nothing else:
/// a bottom tab bar on iPhone, a sidebar-adaptable tab view with sections on iPad,
/// and a split view on the Mac.
struct NavigationHostView: View {
    @Bindable var model: NavigationModel

    var body: some View {
        host.task { await model.observe() }
    }

#if os(macOS)
    private var host: some View {
        NavigationSplitView {
            List(selection: $model.selection) {
                ForEach(model.groups) { group in
                    Section(group.section.title) {
                        ForEach(group.items) { item in
                            row(item)
                        }
                    }
                }
                ForEach(model.ungroupedItems) { item in
                    row(item)
                }
            }
        } detail: {
            if let item = model.selectedItem {
                DestinationView(item: item)
            } else {
                ContentUnavailableView("Nothing selected", systemImage: "sidebar.left")
            }
        }
    }

    private func row(_ item: NavigationItem) -> some View {
        Label(item.title, systemImage: item.systemImage)
            .badge(item.badge ?? 0)
    }
#else
    @ViewBuilder private var host: some View {
        if HostPlatform.current == .pad {
            TabView(selection: $model.selection) {
                ForEach(model.groups) { group in
                    TabSection(group.section.title) {
                        ForEach(group.items) { item in
                            tab(item)
                        }
                    }
                }
                ForEach(model.ungroupedItems) { item in
                    tab(item)
                }
            }
            .tabViewStyle(.sidebarAdaptable)
        } else {
            TabView(selection: $model.selection) {
                ForEach(model.items) { item in
                    tab(item)
                }
            }
        }
    }

    private func tab(_ item: NavigationItem) -> some TabContent<FeatureID?> {
        Tab(
            item.title,
            systemImage: item.systemImage,
            value: FeatureID?.some(item.id),
            role: item.isSearch ? .search : nil
        ) {
            DestinationView(item: item)
        }
        .badge(item.badge ?? 0)
    }
#endif
}
#endif
