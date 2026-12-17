import Cordis
import CordisAppKit
import ShowcaseFeatures
import Testing

@Suite("Notes and Stats depend on the headless Notes Store")
@CordisActor
struct DependencyTests {
    @Test("Without the store, Stats is pending and has no destination")
    func pendingWithoutProvider() async throws {
        try await withShowcase { app in
            await app.manager.disable("notes-store")
            try await app.manager.enable("stats")

            #expect(app.status(of: "stats") == .pending)
            #expect(!app.destinationIDs.contains("stats"))
            #expect(!app.sectionIDs.contains("stats"))
        }
    }

    @Test("Disabling the provider removes the dependents' destinations; enabling it brings them back")
    func followsProvider() async throws {
        try await withShowcase { app in
            try await app.manager.enable("stats")
            #expect(app.status(of: "stats") == .active)
            #expect(app.destinationIDs == ["notes", "timer", "stats"])

            await app.manager.disable("notes-store")
            #expect(app.status(of: "stats") == .pending)
            #expect(app.status(of: "notes") == .pending)
            #expect(app.destinationIDs == ["timer"])

            try await app.manager.enable("notes-store")
            #expect(app.status(of: "stats") == .active)
            #expect(app.destinationIDs == ["notes", "timer", "stats"])
        }
    }

    @Test("Reconfiguring the provider restarts the dependents and keeps them")
    func restartsWithProvider() async throws {
        try await withShowcase { app in
            try await app.manager.enable("stats")
            let before = app.registration(of: "stats")

            await app.manager.setValue(.bool(false), forField: "newestFirst", of: "notes-store")

            #expect(app.status(of: "stats") == .active)
            #expect(app.registration(of: "stats") != before)
        }
    }
}
