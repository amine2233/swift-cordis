import CordisAppKit
import ShowcaseFeatures
import Testing

@Suite("Main-actor view models mirror the graph")
@MainActor
struct ViewModelTests {
    private func launch() async throws -> PluggableApp {
        try await PluggableApp.launch(
            storage: InMemoryPluginStorage(),
            platform: .phone,
            plugins: Showcase.plugins(notes: InMemoryNotesRepository())
        )
    }

    @Test("Adding a search result loads it and its destination appears")
    func addFromSearch() async throws {
        let app = try await launch()
        let navigation = NavigationModel(registry: app.navigation)
        let navigationObservation = Task { await navigation.observe() }
        #expect(await eventually { navigation.items.contains { $0.isSearch } })
        let search = try #require(navigation.items.first { $0.isSearch }?.screen as? SearchScreenModel)
        let observation = Task { await search.features.observe() }
        search.features.query = "forecast"
        #expect(await eventually { search.features.searchResults.map(\.id) == ["weather"] })
        #expect(search.features.searchResults.first?.isEnabled == false)

        await search.features.setEnabled(true, for: "weather")

        #expect(await eventually { search.features.searchResults.first?.status == .active })
        #expect(await eventually { navigation.items.contains { $0.id == "weather" } })
        await app.shutdown()
        await observation.value
        await navigationObservation.value
    }

    @Test("Selection follows the destinations, screens live as long as their registration")
    func navigationModel() async throws {
        let app = try await launch()
        let model = NavigationModel(registry: app.navigation)
        let observation = Task { await model.observe() }
        #expect(await eventually { model.items.count == 5 })
        #expect(model.items.map(\.id) == ["notes", "timer", "plugins", "settings", "search"])
        #expect(model.groups.map(\.section) == [.features, .app])
        #expect(model.ungroupedItems.map(\.id) == ["search"])
        #expect(model.selection == "notes")
        let notesScreen = try #require(model.items.first).screen
        let timerRegistration = model.items[1].registration

        await app.manager.setValue(.int(2), forField: "step", of: "timer")
        #expect(await eventually { model.items[1].registration != timerRegistration })
        #expect(model.items.first?.screen === notesScreen)

        await app.manager.disable("notes")
        #expect(await eventually { model.selection == "timer" })
        #expect(model.selectedItem?.id == "timer")

        await app.shutdown()
        await observation.value
        #expect(model.items.isEmpty)
        #expect(model.selection == nil)
    }

    @Test("The settings model shows the sections of loaded plugins and reports rejections")
    func settingsModel() async throws {
        let app = try await launch()
        let model = SettingsModel(registry: app.settings, manager: app.manager)
        let observation = Task { await model.observe() }
        #expect(await eventually { model.sections.map(\.id) == ["notes-store", "notes", "timer"] })

        try await app.manager.enable("weather")
        #expect(await eventually { model.sections.map(\.id) == ["notes-store", "notes", "weather", "timer"] })
        let city = try #require(model.sections.first { $0.id == "weather" }?.fields.first { $0.id == "city" })

        await model.setValue(.string(""), of: city, in: "weather")
        #expect(model.rejections["weather"] == "City must not be empty")

        await model.setValue(.string("Nice"), of: city, in: "weather")
        #expect(model.rejections["weather"] == nil)
        #expect(await eventually { model.value(of: city, in: "weather") == .string("Nice") })

        await app.manager.disable("weather")
        #expect(await eventually { model.sections.map(\.id) == ["notes-store", "notes", "timer"] })
        await app.shutdown()
        await observation.value
    }
}
