import CordisKernel
import CordisTesting
import Testing
@testable import CordisDiagnostics

@CordisActor
@Suite
struct ReportTests {
    /// Triggers at least one diagnostic in every scope.
    private func loadBrokenGraph(in app: Context) async {
        await app.plugin(CycleA.self)
        await app.plugin(CycleB.self)
        await app.isolate(AKey.self, label: "tenant").plugin(ProvidesA.self)
        await app.plugin(Failing.self)
    }

    @Test
    func targetedScopesOnlyReturnTheirCodesAndAllConcatenatesThem() async {
        await withTestApp { app, _ in
            await loadBrokenGraph(in: app)
            let dependencies = app.diagnose(.dependencies).diagnostics
            let cycles = app.diagnose(.cycles).diagnostics
            let realms = app.diagnose(.realms).diagnostics
            let status = app.diagnose(.status).diagnostics
            #expect(dependencies.map(\.code) == [.missingRequiredService, .missingRequiredService])
            #expect(cycles.map(\.code) == [.circularDependency])
            #expect(realms.map(\.code) == [.realmMismatch])
            #expect(status.map(\.code) == [.pendingPlugin, .pendingPlugin, .failedPlugin])
            #expect(app.diagnose().diagnostics == dependencies + cycles + realms + status)
        }
    }

    @Test
    func diagnosingHasNoSideEffect() async {
        await withTestApp { app, events in
            await loadBrokenGraph(in: app)
            let before = app.snapshot()
            let eventCount = events.all.count

            _ = app.diagnose()

            let after = app.snapshot()
            #expect(events.all.count == eventCount)
            #expect(after.plugins.map(\.status) == before.plugins.map(\.status))
            #expect(after.slots.map(\.generation) == before.slots.map(\.generation))
        }
    }

    @Test
    func cleanGraphHasNothingToReport() async {
        await withTestApp { app, _ in
            await app.plugin(ProvidesA.self)
            await app.plugin(NeedsA.self)
            let report = app.diagnose()
            #expect(report.diagnostics.isEmpty)
            #expect(report.errors.isEmpty)
            #expect(report.plugins.map(\.name) == ["ProvidesA", "NeedsA"])
            #expect(ConsoleFormatter().format(report).isEmpty)
        }
    }

    @Test
    func brokenGraphFormatsToSections() async {
        await withTestApp { app, _ in
            await loadBrokenGraph(in: app)
            #expect(ConsoleFormatter().format(app.diagnose()) == """
            Cordis diagnostics: 5 errors, 2 warnings

            Active plugins
              - ProvidesA

            Missing required services
              - error: CycleA requires BKey (realm shared), which is not available
              - error: CycleB requires AKey (realm shared), which is not available

            Circular dependencies
              - error: CycleA → CycleB → CycleA

            Realm mismatches
              - error: CycleB expects AKey in realm shared, but it was found in realm tenant (ProvidesA)

            Pending plugins
              - warning: CycleA is waiting for BKey (realm shared)
              - warning: CycleB is waiting for AKey (realm shared)

            Failed plugins
              - error: Failing failed: Boom()
            """)
        }
    }

    @Test
    func visitorSeesPluginsThenSlotsThenDependencies() async {
        struct Recorder: RuntimeVisitor {
            var log: [String] = []
            mutating func visit(_ plugin: PluginInfo) {
                log.append("plugin \(plugin.name)")
            }

            mutating func visit(_ slot: SlotInfo) {
                log.append("slot \(slot.service)")
            }

            mutating func visit(_ dependency: DependencyInfo) {
                log.append("dependency \(dependency.slot)")
            }
        }
        await withTestApp { app, _ in
            await app.plugin(ProvidesA.self)
            await app.plugin(NeedsA.self)
            var recorder = Recorder()
            app.snapshot().accept(&recorder)
            #expect(recorder.log == ["plugin ProvidesA", "plugin NeedsA", "slot AKey", "dependency AKey"])
        }
    }
}
