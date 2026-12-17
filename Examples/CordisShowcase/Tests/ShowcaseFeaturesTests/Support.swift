import Cordis
import CordisAppKit
import CordisTesting
import ShowcaseFeatures

/// Launches the sample app without its screens, runs `body`, and always shuts it down.
@CordisActor
func withShowcase(
    storage: any PluginStorage = InMemoryPluginStorage(),
    notes: any NotesRepository = InMemoryNotesRepository(),
    clock: any Clock<Duration> = ManualClock(),
    _ body: @CordisActor (PluggableApp) async throws -> Void
) async throws {
    let app = try await PluggableApp.launch(
        storage: storage,
        platform: .phone,
        screens: [],
        plugins: Showcase.plugins(notes: notes, clock: clock)
    )
    do {
        try await body(app)
    } catch {
        await app.shutdown()
        throw error
    }
    await app.shutdown()
}

extension PluggableApp {
    var destinationIDs: [FeatureID] {
        navigation.contributions.map(\.item.id)
    }

    var sectionIDs: [FeatureID] {
        settings.contributions.map(\.item.id)
    }

    func status(of id: FeatureID) -> FeatureStatus? {
        manager.states.first { $0.id == id }?.status
    }

    func registration(of id: FeatureID) -> RegistrationID? {
        navigation.contributions.first { $0.item.id == id }?.registration
    }
}

/// Polls until a main-actor observation catches up with the graph; gives up after about five seconds.
@MainActor
func eventually(_ condition: () -> Bool) async -> Bool {
    for _ in 0 ..< 5_000 {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(1))
    }
    return condition()
}
