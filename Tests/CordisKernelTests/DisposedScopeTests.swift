import Testing
@testable import CordisKernel

enum ScopeRaceKey: ServiceKey { typealias Value = String }

enum NeverApplied: Plugin {
    static func apply(_ ctx: Context, config: Probe) async throws {
        config.log.append("apply")
    }
}

/// Registrations racing with (or arriving after) the disposal of their scope must be undone
/// before the call returns, not later in an unstructured task.
@CordisActor
@Suite
struct DisposedScopeTests {
    @Test
    func provideWhosePropagationDisposesTheScopeLeavesNothingPublished() async {
        let app = Context.root()
        app.on(ServiceChanged.self) { event in
            if event.isAvailable { await app.dispose() }
        }

        await #expect(throws: CordisError.self) {
            try await app.provide(ScopeRaceKey.self, "value")
        }
        #expect(app[ScopeRaceKey.self] == nil)
        #expect(app.snapshot().slots.isEmpty)
    }

    @Test
    func pluginOnDisposedContextIsNeverRegistered() async {
        let app = Context.root(), probe = Probe()
        await app.dispose()

        let handle = await app.plugin(NeverApplied.self, probe)

        #expect(handle.status == .disposed)
        #expect(app.snapshot().plugins.isEmpty)
        #expect(probe.log.isEmpty)
    }

    @Test
    func effectWhoseSetupDisposesTheScopeIsTornDownBeforeReturning() async throws {
        let app = Context.root(), probe = Probe()

        let handle = try await app.effect {
            await app.dispose()
            return { probe.log.append("teardown") }
        }

        #expect(probe.log == ["teardown"])
        #expect(handle.isDisposed)
    }

    @Test
    func listenerOnDisposedContextIsNeverRegistered() async {
        let app = Context.root()
        await app.dispose()

        let handle = app.on(Ping.self) { _ in }

        #expect(handle.isDisposed)
        #expect(app.registry.listenerCount(for: Ping.self) == 0)
    }
}
