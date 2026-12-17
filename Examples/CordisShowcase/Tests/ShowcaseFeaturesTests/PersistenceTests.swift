import Cordis
import CordisAppKit
import Foundation
import ShowcaseFeatures
import Testing

@Suite("The user's choices and data survive a relaunch")
@CordisActor
struct PersistenceTests {
    @Test("Enabled features and settings are restored")
    func relaunch() async throws {
        let storage = InMemoryPluginStorage()
        try await withShowcase(storage: storage) { app in
            try await app.manager.enable("weather")
            await app.manager.disable("timer")
            await app.manager.setValue(.string("Lyon"), forField: "city", of: "weather")
        }

        try await withShowcase(storage: storage) { app in
            #expect(app.destinationIDs == ["notes", "weather"])
            let weather = try #require(app.manager.states.first { $0.id == "weather" })
            let city = SettingField.text("city", title: "City", default: "")
            #expect(weather.values[city] == .string("Lyon"))
        }
    }

    @Test("Disabling everything is remembered and is not mistaken for a first launch")
    func emptySelection() async throws {
        let storage = InMemoryPluginStorage()
        try await withShowcase(storage: storage) { app in
            for id in ["notes-store", "notes", "timer"] as [FeatureID] {
                await app.manager.disable(id)
            }
        }

        try await withShowcase(storage: storage) { app in
            #expect(app.destinationIDs.isEmpty)
            #expect(app.manager.states.allSatisfy { !$0.isEnabled })
        }
    }

    @Test("Notes outlive the plugin that manages them")
    func notesSurviveDisable() async throws {
        try await withShowcase { app in
            let notes = try app.context.require(NotesServiceKey.self)
            notes.add("first")
            notes.add("   ")
            notes.add("second")

            await app.manager.disable("notes-store")
            #expect(app.context[NotesServiceKey.self] == nil)
            try await app.manager.enable("notes-store")

            let restored = try app.context.require(NotesServiceKey.self)
            #expect(restored.notes.map(\.text) == ["second", "first"])
            #expect(NoteStatistics(restored.notes).wordCount == 2)
        }
    }

    @Test("UserDefaultsNotesRepository round-trips")
    func userDefaults() {
        let suite = "ShowcaseFeaturesTests.\(UUID().uuidString)"
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }

        UserDefaultsNotesRepository(suiteName: suite).saveNotes([Note(text: "kept")])

        #expect(UserDefaultsNotesRepository(suiteName: suite).loadNotes().map(\.text) == ["kept"])
    }
}
