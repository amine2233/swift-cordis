import CordisKernel
import CordisTesting
import Testing
@testable import CordisDiagnostics

@CordisActor
@Suite
struct RealmAndStatusDiagnosticsTests {
    @Test
    func serviceInAnotherRealmIsAMismatch() async {
        await withTestApp { app, _ in
            await app.plugin(NeedsA.self)
            await app.isolate(AKey.self, label: "tenant").plugin(ProvidesA.self)
            #expect(app.diagnose(.realms).diagnostics == [
                Diagnostic(
                    severity: .error,
                    code: .realmMismatch,
                    message: "NeedsA expects AKey in realm shared, but it was found in realm tenant (ProvidesA)",
                    plugins: app.snapshot().plugins.map(\.id)
                )
            ])
        }
    }

    @Test
    func optionalMismatchIsAWarningAndNamesRoot() async throws {
        try await withTestApp { app, _ in
            await app.plugin(UsesA.self)
            try await app.isolate(AKey.self, label: "tenant").provide(AKey.self, 1)
            let diagnostics = app.diagnose(.realms).diagnostics
            #expect(diagnostics.map(\.severity) == [.warning])
            #expect(diagnostics.map(\.message) == [
                "UsesA expects AKey in realm shared, but it was found in realm tenant (root)"
            ])
        }
    }

    @Test
    func differentKeysWithTheSameNameAreNotAMismatch() async throws {
        #expect(FirstModule.SameNameKey.id.description == SecondModule.SameNameKey.id.description)
        try await withTestApp { app, _ in
            await app.plugin(NeedsFirstSameName.self)
            try await app.isolate(SecondModule.SameNameKey.self, label: "tenant")
                .provide(SecondModule.SameNameKey.self, 1)
            #expect(app.diagnose(.realms).diagnostics.isEmpty)
        }
    }

    @Test
    func pendingPluginNamesWhatItWaitsFor() async {
        await withTestApp { app, _ in
            await app.plugin(NeedsA.self)
            let diagnostics = app.diagnose(.status).diagnostics
            #expect(diagnostics.map(\.code) == [.pendingPlugin])
            #expect(diagnostics.map(\.severity) == [.warning])
            #expect(diagnostics.map(\.message) == ["NeedsA is waiting for AKey (realm shared)"])
        }
    }

    @Test
    func failedPluginIncludesTheErrorText() async {
        await withTestApp { app, _ in
            await app.plugin(Failing.self)
            let diagnostics = app.diagnose(.status).diagnostics
            #expect(diagnostics.map(\.code) == [.failedPlugin])
            #expect(diagnostics.map(\.severity) == [.error])
            #expect(diagnostics.map(\.message) == ["Failing failed: Boom()"])
        }
    }

    @Test
    func restartLoopIsNotReportedAsAPlainFailure() async throws {
        try await withTestApp { app, events in
            await app.plugin(Looping.self)
            await app.plugin(CycleB.self)
            let halted = try #require(app.snapshot().plugins.first { $0.isHalted })
            let loop = try #require(
                events.ofType(PluginFailed.self).first?.error as? RestartLoopDetected
            )

            let errors = app.diagnose(.status).errors
            #expect(errors.map(\.code) == [.restartLoop])
            #expect(errors.first?.plugins == [halted.id])
            #expect(errors.first?.message == "\(halted.name) was halted: \(loop)")
        }
    }
}
