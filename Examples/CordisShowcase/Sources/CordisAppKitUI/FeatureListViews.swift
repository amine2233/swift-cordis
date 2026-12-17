#if canImport(SwiftUI)
import CordisAppKit
import SwiftUI

/// The search bar that adds features.
struct FeatureSearchView: View {
    @Bindable var model: FeaturesModel

    var body: some View {
        let results = model.searchResults
        List(results) { item in
            HStack {
                FeatureSummaryView(item: item)
                Spacer()
                if item.isEnabled {
                    FeatureStatusView(status: item.status)
                } else {
                    Button("Add") {
                        Task { await model.setEnabled(true, for: item.id) }
                    }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("Add \(item.descriptor.name)")
                }
            }
        }
        .overlay {
            if results.isEmpty { ContentUnavailableView.search(text: model.query) }
        }
        .searchable(text: $model.query, prompt: "Search features")
        .task { await model.observe() }
    }
}

/// Enable and disable plugins, with their live status.
struct PluginManagerView: View {
    let model: FeaturesModel

    var body: some View {
        List(model.items) { item in
            VStack(alignment: .leading) {
                Toggle(isOn: Binding(
                    get: { item.isEnabled },
                    set: { isEnabled in Task { await model.setEnabled(isEnabled, for: item.id) } }
                )) {
                    FeatureSummaryView(item: item)
                }
                if item.isEnabled {
                    FeatureStatusView(status: item.status)
                }
                if case let .failed(message) = item.status {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button("Reset settings") {
                        Task { await model.resetSettings(of: item.id) }
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
        .task { await model.observe() }
    }
}

struct FeatureSummaryView: View {
    let item: FeatureItem

    var body: some View {
        Label {
            VStack(alignment: .leading) {
                Text(item.descriptor.name)
                Text(item.descriptor.summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !item.requirementNames.isEmpty {
                    Text("Requires \(item.requirementNames.formatted())")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if !item.descriptor.platforms.contains(.current) {
                    Text("Has no screen on this device")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } icon: {
            Image(systemName: item.descriptor.systemImage)
        }
    }
}

struct FeatureStatusView: View {
    let status: FeatureStatus

    var body: some View {
        switch status {
        case .disabled: EmptyView()
        case .pending: Label("Pending", systemImage: "hourglass").foregroundStyle(.orange)
        case .loading: Label("Loading", systemImage: "arrow.triangle.2.circlepath")
            .foregroundStyle(.secondary)
        case .active: Label("Active", systemImage: "checkmark.circle").foregroundStyle(.green)
        case .failed: Label("Failed", systemImage: "xmark.octagon").foregroundStyle(.red)
        }
    }
}
#endif
