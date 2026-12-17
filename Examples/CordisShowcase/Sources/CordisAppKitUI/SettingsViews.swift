#if canImport(SwiftUI)
import CordisAppKit
import SwiftUI

/// One section per loaded plugin.
struct SettingsScreen: View {
    let model: SettingsModel

    var body: some View {
        Form {
            ForEach(model.sections, id: \.id) { section in
                Section {
                    ForEach(section.fields) { field in
                        SettingRow(model: model, feature: section.id, field: field)
                    }
                } header: {
                    Text(section.title)
                } footer: {
                    if let rejection = model.rejections[section.id] {
                        Text(rejection).foregroundStyle(.red)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .overlay {
            if model.sections.isEmpty {
                ContentUnavailableView(
                    "No settings",
                    systemImage: "gear",
                    description: Text("Add a feature.")
                )
            }
        }
        .task { await model.observe() }
    }
}

struct SettingRow: View {
    let model: SettingsModel
    let feature: FeatureID
    let field: SettingField

    private var value: SettingValue {
        model.value(of: field, in: feature)
    }

    var body: some View {
        switch field.control {
        case .toggle:
            Toggle(field.title, isOn: Binding(
                get: { value.boolValue },
                set: { save(.bool($0)) }
            ))
        case let .choice(options):
            Picker(field.title, selection: Binding(
                get: { value.stringValue },
                set: { save(.string($0)) }
            )) {
                ForEach(options, id: \.self) { Text($0) }
            }
        case let .stepper(range):
            Stepper(
                "\(field.title): \(value.intValue)",
                value: Binding(get: { value.intValue }, set: { save(.int($0)) }),
                in: range
            )
        case .text:
            SettingTextField(title: field.title, value: value.stringValue) { text in
                await model.setValue(.string(text), of: field, in: feature)
            }
        }
    }

    private func save(_ value: SettingValue) {
        Task { await model.setValue(value, of: field, in: feature) }
    }
}

/// Commits on submit or focus loss, so a plugin is not restarted on every keystroke.
struct SettingTextField: View {
    let title: String
    let value: String
    let commit: @MainActor (String) async -> SettingChangeOutcome
    @State private var draft = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField(title, text: $draft)
            .focused($isFocused)
            .onSubmit { submit() }
            .onChange(of: isFocused) { _, isFocused in
                if !isFocused { submit() }
            }
            .onChange(of: value, initial: true) { _, value in
                draft = value
            }
    }

    private func submit() {
        guard draft != value else { return }

        Task {
            // A refused value goes back to the saved one; the reason shows under the section.
            if case .rejected = await commit(draft) { draft = value }
        }
    }
}
#endif
