import Testing
@testable import CordisKernel

enum RaceKey: ServiceKey { typealias Value = String }

/// Suspends in `apply` long enough for the test to dispose it mid-flight.
enum SlowStarter: Plugin {
    static func apply(_ ctx: Context, config: Probe) async throws {
        config.log.append("apply")
        try await Task.sleep(for: .milliseconds(20))
        try await ctx.provide(RaceKey.self, "slow")
    }
}

/// Optionally injects `RaceKey`; its teardown publishes `RaceKey` from the root,
/// so stopping it changes one of its own dependencies mid-dispose.
enum SelfTriggering: Plugin {
    static let inject = Inject(optional: [RaceKey.self])
    static func apply(_ ctx: Context, config: (Probe, Context)) async throws {
        let (probe, root) = config
        probe.log.append("start:\(ctx[RaceKey.self] ?? "nil")")
        ctx.onDispose {
            probe.log.append("stop")
            try await root.provide(RaceKey.self, "late")
        }
    }
}

@CordisActor
@Suite
struct DisposeRaceTests {
    @Test
    func disposeDuringApplyEndsDisposedWithoutFailure() async throws {
        let app = Context.root(), probe = Probe()
        var failures = 0
        app.on(PluginFailed.self) { _ in failures += 1 }
        let task = Task { @CordisActor in await app.plugin(SlowStarter.self, probe) }
        await settle { probe.log == ["apply"] }

        let fork = try #require(app.registry.orderedForks.first)
        await fork.dispose()
        let handle = await task.value

        #expect(handle.status == .disposed)
        #expect(failures == 0)
        #expect(app[RaceKey.self] == nil)
    }

    @Test
    func updateAfterDisposeIsRejectedAndDoesNotRestart() async throws {
        let app = Context.root(), probe = Probe()
        let task = Task { @CordisActor in await app.plugin(SlowStarter.self, probe) }
        await settle { probe.log == ["apply"] }
        await app.dispose()
        let handle = await task.value

        let outcome = await handle.update(probe)
        try await Task.sleep(for: .milliseconds(40))

        guard case .rejected = outcome else {
            Issue.record("expected .rejected, got \(outcome)")
            return
        }

        #expect(handle.status == .disposed)
        #expect(probe.log == ["apply"])
        #expect(app[RaceKey.self] == nil)
    }

    @Test
    func dependencyChangeDuringDisposeDoesNotRestartTheFork() async {
        let app = Context.root(), probe = Probe()
        let handle = await app.plugin(SelfTriggering.self, (probe, app))
        await handle.dispose()

        #expect(handle.status == .disposed)
        #expect(probe.log == ["start:nil", "stop"])
        #expect(app.snapshot().plugins.isEmpty)
    }
}

/// Yields until `condition` holds (kernel tests cannot depend on CordisTesting).
@CordisActor
private func settle(until condition: () -> Bool) async {
    for _ in 0 ..< 10_000 where !condition() {
        await Task.yield()
    }
}
