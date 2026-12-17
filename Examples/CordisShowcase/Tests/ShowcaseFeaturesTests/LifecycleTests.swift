import Cordis
import CordisAppKit
import ShowcaseFeatures
import Testing

@Suite("Destinations and settings sections follow plugin scopes")
@CordisActor
struct LifecycleTests {
    @Test("First launch loads the default features")
    func defaults() async throws {
        try await withShowcase { app in
            #expect(app.destinationIDs == ["notes", "timer"])
            #expect(app.sectionIDs == ["notes-store", "notes", "timer"])
        }
    }

    @Test("Loading a plugin adds its destination and section; disposing its handle removes them")
    func scopeTeardownRemovesContributions() async throws {
        try await withShowcase { app in
            let handle = await app.context.plugin(
                WeatherFeature.self,
                WeatherFeature.Config(values: SettingsValues())
            )
            #expect(app.destinationIDs == ["notes", "weather", "timer"])
            #expect(app.sectionIDs == ["notes-store", "notes", "weather", "timer"])

            await handle.dispose()

            #expect(app.destinationIDs == ["notes", "timer"])
            #expect(app.sectionIDs == ["notes-store", "notes", "timer"])
        }
    }

    @Test("Enable and disable through the manager", arguments: ["weather", "timer", "notes"] as [FeatureID])
    func enableThenDisable(id: FeatureID) async throws {
        try await withShowcase { app in
            try await app.manager.enable(id)
            #expect(app.destinationIDs.contains(id))
            #expect(app.sectionIDs.contains(id))
            #expect(app.status(of: id) == .active)

            await app.manager.disable(id)

            #expect(!app.destinationIDs.contains(id))
            #expect(!app.sectionIDs.contains(id))
            #expect(app.status(of: id) == .disabled)
        }
    }

    @Test("Enabling an unknown feature throws")
    func unknownFeature() async throws {
        try await withShowcase { app in
            await #expect(throws: PluginManagerError.unknownFeature("nope")) {
                try await app.manager.enable("nope")
            }
        }
    }

    @Test("Overlapping enable and disable run in call order and leak no plugin")
    func overlappingOperations() async throws {
        try await withShowcase { app in
            let baseline = app.context.snapshot().plugins.count
            for _ in 0 ..< 20 {
                async let enabled: Void = app.manager.enable("weather")
                async let disabled: Void = app.manager.disable("weather")
                _ = try await (enabled, disabled)
                await app.manager.disable("weather")
            }
            #expect(app.status(of: "weather") == .disabled)
            #expect(app.context.snapshot().plugins.count == baseline)
        }
    }

    @Test("Shutdown unloads every plugin")
    func shutdown() async throws {
        let app = try await PluggableApp.launch(
            storage: InMemoryPluginStorage(),
            platform: .phone,
            plugins: Showcase.plugins(notes: InMemoryNotesRepository())
        )
        await app.shutdown()
        #expect(app.destinationIDs.isEmpty)
        #expect(app.sectionIDs.isEmpty)
        #expect(app.catalog.contributions.isEmpty)
        #expect(app.context.snapshot().plugins.isEmpty)
    }
}
