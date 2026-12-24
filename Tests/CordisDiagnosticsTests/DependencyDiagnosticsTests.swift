import CordisKernel
import CordisTesting
import Testing
@testable import CordisDiagnostics

@CordisActor
@Suite
struct DependencyDiagnosticsTests {
    @Test
    func missingRequiredServiceIsAnError() async {
        await withTestApp { app, _ in
            await app.plugin(NeedsA.self)
            let id = app.snapshot().plugins[0].id
            #expect(app.diagnose(.dependencies).diagnostics == [
                Diagnostic(
                    severity: .error,
                    code: .missingRequiredService,
                    message: "NeedsA requires AKey (realm shared), which is not available",
                    plugins: [id]
                )
            ])
        }
    }

    @Test
    func missingOptionalServiceIsAWarning() async {
        await withTestApp { app, _ in
            let handle = await app.plugin(UsesA.self)
            #expect(handle.status == .active)

            let report = app.diagnose()
            #expect(report.errors.isEmpty)
            #expect(report.warnings.map(\.code) == [.missingOptionalService])
            #expect(report.warnings.map(\.message) == [
                "UsesA optionally uses AKey (realm shared), which is not available"
            ])
        }
    }

    @Test
    func serviceProvidedByRootIsNotMissing() async throws {
        try await withTestApp { app, _ in
            try await app.provide(AKey.self, 1)
            await app.plugin(NeedsA.self)
            #expect(app.diagnose().diagnostics.isEmpty)
        }
    }

    @Test
    func twoPluginsDeclaringTheSameSlotConflict() async {
        await withTestApp { app, _ in
            await app.plugin(ProvidesA.self)
            await app.plugin(DeclaresA.self)
            #expect(app.diagnose(.dependencies).diagnostics == [
                Diagnostic(
                    severity: .error,
                    code: .providerConflict,
                    message: "AKey (realm shared) has more than one provider: ProvidesA, DeclaresA",
                    plugins: app.snapshot().plugins.map(\.id)
                )
            ])
        }
    }

    @Test
    func rootAndADeclaringPluginConflict() async throws {
        try await withTestApp { app, _ in
            try await app.provide(AKey.self, 1)
            await app.plugin(DeclaresA.self)
            let report = app.diagnose(.dependencies)
            #expect(report.diagnostics.map(\.code) == [.providerConflict])
            #expect(report.diagnostics.map(\.message) == [
                "AKey (realm shared) has more than one provider: DeclaresA, root"
            ])
            #expect(report.diagnostics.first?.plugins == app.snapshot().plugins.map(\.id))
        }
    }

    @Test
    func singleDeclaringProviderDoesNotConflictWithItself() async {
        await withTestApp { app, _ in
            await app.plugin(ProvidesA.self)
            #expect(app.diagnose(.dependencies).diagnostics.isEmpty)
        }
    }

    @Test
    func sameServiceInTwoRealmsDoesNotConflict() async {
        await withTestApp { app, _ in
            await app.plugin(ProvidesA.self)
            await app.isolate(AKey.self, label: "tenant").plugin(ProvidesA.self)
            #expect(app.diagnose().diagnostics.isEmpty)
        }
    }
}
