import Testing
@testable import CordisKernel

enum LoopAKey: ServiceKey { typealias Value = String }
enum LoopBKey: ServiceKey { typealias Value = String }

/// Provides `LoopAKey` and optionally injects `LoopBKey`.
enum LoopA: Plugin {
    static let inject = Inject(optional: [LoopBKey.self])
    static func apply(_ ctx: Context, config: Probe) async throws {
        config.log.append("a")
        try await ctx.provide(LoopAKey.self, "a")
    }
}

/// Requires `LoopAKey` and provides `LoopBKey`: every restart of `LoopA` restarts `LoopB`,
/// whose new `LoopBKey` restarts `LoopA` again.
enum LoopB: Plugin {
    static let inject = Inject(required: [LoopAKey.self])
    static func apply(_ ctx: Context, config: Probe) async throws {
        config.log.append("b")
        try await ctx.provide(LoopBKey.self, "b")
    }
}

@CordisActor
@Suite
struct RestartLoopTests {
    @Test
    func dependencyCycleIsHaltedInsteadOfSpinningForever() async {
        let app = Context.root(), probe = Probe()
        var loops: [RestartLoopDetected] = []
        app.on(PluginFailed.self) { event in
            if let loop = event.error as? RestartLoopDetected { loops.append(loop) }
        }

        let a = await app.plugin(LoopA.self, probe)
        let b = await app.plugin(LoopB.self, probe)

        #expect(loops.count == 1)
        let halted = [a.status, b.status].filter { if case .failed = $0 { true } else { false } }
        #expect(halted.count == 1)
        #expect(probe.log.count < 4 * Fork.maxReconcileRounds)
    }

    @Test
    func haltedForkStaysQuietUntilUpdated() async throws {
        let app = Context.root(), probe = Probe()
        let a = await app.plugin(LoopA.self, probe)
        let b = await app.plugin(LoopB.self, probe)
        let (halted, other) = isFailed(a.status) ? (a.fork, b.fork) : (b.fork, a.fork)
        try #require(isFailed(halted.status))

        // Restarting the other side of the cycle changes the halted fork's dependencies,
        // but it must not wake up on its own.
        await other.dispose()
        #expect(isFailed(halted.status))

        // An explicit update retries it: no longer failed (pending or active depending on its injections).
        let retried = halted === a.fork
            ? await a.update(probe)
            : await b.update(probe)
        guard case .applied = retried else {
            Issue.record("expected .applied, got \(retried)")
            return
        }

        #expect(!isFailed(halted.status))
    }
}

private func isFailed(_ status: Fork.Status) -> Bool {
    if case .failed = status { true } else { false }
}
