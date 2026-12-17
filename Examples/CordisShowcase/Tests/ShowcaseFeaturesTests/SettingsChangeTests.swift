import Cordis
import CordisAppKit
import ShowcaseFeatures
import Testing

@Suite("Changing a setting hot-reconfigures the plugin")
@CordisActor
struct SettingsChangeTests {
    @Test("A new value restarts the plugin with the new typed config")
    func update() async throws {
        try await withShowcase { app in
            try await app.manager.enable("weather")
            let before = app.registration(of: "weather")

            let outcome = await app.manager.setValue(.string("Lyon"), forField: "city", of: "weather")

            #expect(outcome == .applied)
            #expect(app.registration(of: "weather") != before)
            #expect(await weatherCity(of: app) == "Lyon")
        }
    }

    @Test("The current value does not restart the plugin")
    func unchanged() async throws {
        try await withShowcase { app in
            try await app.manager.enable("weather")
            let before = app.registration(of: "weather")

            let outcome = await app.manager.setValue(.string("Paris"), forField: "city", of: "weather")

            #expect(outcome == .unchanged)
            #expect(app.registration(of: "weather") == before)
        }
    }

    @Test("A config refused by validate is not saved and the plugin keeps running", arguments: [true, false])
    func rejected(isLoaded: Bool) async throws {
        let storage = InMemoryPluginStorage()
        try await withShowcase(storage: storage) { app in
            if isLoaded { try await app.manager.enable("weather") }
            let before = app.registration(of: "weather")

            let outcome = await app.manager.setValue(.string("  "), forField: "city", of: "weather")

            #expect(outcome == .rejected("City must not be empty"))
            #expect(storage.value(forKey: "weather.city") == nil)
            #expect(app.registration(of: "weather") == before)
        }
    }

    @Test(
        "Unknown fields and values outside the field's domain are refused",
        arguments: [("nope", SettingValue.bool(true)), ("step", .int(99)), ("step", .string("1"))]
    )
    func invalidInput(field: String, value: SettingValue) async throws {
        try await withShowcase { app in
            let outcome = await app.manager.setValue(value, forField: field, of: "timer")

            guard case .rejected = outcome else {
                Issue.record("expected a rejection, got \(outcome)")
                return
            }
        }
    }

    @Test("A restart publishes the navigation once, never without the restarting destination")
    func restartIsAtomicForObservers() async throws {
        try await withShowcase { app in
            let updates = app.navigation.updates()

            await app.manager.setValue(.int(2), forField: "step", of: "timer")
            await app.shutdown()

            var published: [[FeatureID]] = []
            for await contributions in updates {
                published.append(contributions.map(\.item.id))
            }
            // The current list, one publication for the whole restart, then shutdown's removals.
            #expect(published.prefix(2) == [["notes", "timer"], ["notes", "timer"]])
            #expect(published.dropFirst(2).allSatisfy { $0.count < 2 })
        }
    }

    @Test("A failing apply reports failed, rolls back, and recovers by resetting the settings")
    func failureAndRecovery() async throws {
        try await withShowcase { app in
            try await app.manager.enable("weather")

            await app.manager.setValue(.bool(true), forField: "outage", of: "weather")

            guard case .failed = app.status(of: "weather") else {
                Issue.record("expected .failed, got \(String(describing: app.status(of: "weather")))")
                return
            }

            #expect(!app.destinationIDs.contains("weather"))
            #expect(!app.sectionIDs.contains("weather"))

            await app.manager.resetSettings(of: "weather")

            #expect(app.status(of: "weather") == .active)
            #expect(app.destinationIDs.contains("weather"))
        }
    }

    private func weatherCity(of app: PluggableApp) async -> String? {
        guard let item = app.navigation.contributions.first(where: { $0.item.id == "weather" })?.item else {
            return nil
        }

        return await MainActor.run { (item.makeScreen() as? WeatherScreenModel)?.city }
    }
}
