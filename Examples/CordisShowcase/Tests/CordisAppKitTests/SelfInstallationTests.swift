import Cordis
import CordisAppKit
import Testing

@Suite("Plugins install themselves")
@CordisActor
struct SelfInstallationTests {
    @Test("A host with no plugin has no destination, section or catalog entry")
    func emptyHost() async throws {
        try await withApp { app in
            #expect(app.destinationIDs.isEmpty)
            #expect(app.settings.contributions.isEmpty)
            #expect(app.catalog.contributions.isEmpty)
        }
    }

    @Test("A listed feature has no destination until enabled, installs it, and takes it away")
    func enableAndDisable() async throws {
        try await withApp(plugins: [.feature(PageFeature.self)]) { app in
            #expect(app.catalog.contributions.map(\.item.id) == ["page"])
            #expect(app.destinationIDs.isEmpty)

            try await app.manager.enable("page")
            #expect(app.destinationIDs == ["page"])

            await app.manager.disable("page")
            #expect(app.destinationIDs.isEmpty)
        }
    }

    @Test("A headless feature is active and adds no destination")
    func headless() async throws {
        try await withApp(plugins: [.feature(HeadlessFeature.self)]) { app in
            #expect(app.manager.states.map(\.status) == [.active])
            #expect(app.destinationIDs.isEmpty)
        }
    }

    @Test("A plugin nobody knows about installs itself, and disposal removes it")
    func thirdParty() async throws {
        try await withApp { app in
            let handle = await app.context.plugin(ThirdPartyPlugin.self)
            #expect(app.destinationIDs == ["third"])
            #expect(app.navigation.contributions.first?.item.badge == 3)

            await handle.dispose()

            #expect(app.destinationIDs.isEmpty)
        }
    }

    @Test("The host skips destinations declared for another platform", arguments: HostPlatform.allCases)
    func platformAvailability(platform: HostPlatform) async throws {
        try await withApp(platform: platform, plugins: [.feature(MacOnlyFeature.self)]) { app in
            try await app.manager.enable("mac-only")

            #expect(app.manager.states.map(\.status) == [.active])
            #expect(app.destinationIDs == (platform == .mac ? ["mac-only"] : []))
        }
    }

    @Test("Search, Plugins and Settings are plugins; the Mac uses its Settings window instead", arguments: [
        (HostPlatform.phone, ["plugins", "settings", "search"] as [FeatureID]),
        (.pad, ["plugins", "settings", "search"]),
        (.mac, ["plugins", "search"])
    ])
    func standardScreens(platform: HostPlatform, expected: [FeatureID]) async throws {
        try await withApp(platform: platform, screens: BundledPlugin.standardScreens) { app in
            #expect(app.destinationIDs == expected)
        }
    }

    @Test("Unlisting a feature unloads it but keeps the user's choice")
    func unlisting() async throws {
        let storage = InMemoryPluginStorage()
        try await withApp(storage: storage) { app in
            let listing = await app.context.plugin(CatalogListing<PageFeature>.self)
            try await app.manager.enable("page")

            await listing.dispose()

            #expect(app.destinationIDs.isEmpty)
            #expect(app.manager.states.isEmpty)
            #expect(storage.enabledFeatures()?.contains("page") == true)
        }
    }
}
