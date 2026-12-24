import CordisTesting
import Testing
@testable import CordisDiagnostics
@testable import CordisKernel

@CordisActor
@Suite
struct CycleDiagnosticsTests {
    @Test
    func pendingPluginsRequiringEachOtherAreADeclaredCycle() async {
        await withTestApp { app, _ in
            await app.plugin(CycleA.self)
            await app.plugin(CycleB.self)
            let snapshot = app.snapshot()
            #expect(snapshot.plugins.map(\.status) == [.pending, .pending])
            #expect(snapshot.dependencies.allSatisfy { $0.provider == nil })
            #expect(app.diagnose(.cycles).diagnostics == [
                Diagnostic(
                    severity: .error,
                    code: .circularDependency,
                    message: "CycleA → CycleB → CycleA",
                    plugins: snapshot.plugins.map(\.id)
                )
            ])
        }
    }

    @Test
    func cycleThroughAnOptionalInjectionIsAWarning() async {
        await withTestApp { app, _ in
            await app.plugin(OptionalCycleA.self)
            await app.plugin(CycleB.self)
            let diagnostics = app.diagnose(.cycles).diagnostics
            #expect(diagnostics.map(\.code) == [.potentialCircularDependency])
            #expect(diagnostics.map(\.severity) == [.warning])
            #expect(diagnostics.map(\.message) == [
                "OptionalCycleA → CycleB → OptionalCycleA (through an optional service)"
            ])
        }
    }

    @Test
    func twoDependenciesBetweenTheSamePluginsGiveOneCycle() async {
        await withTestApp { app, _ in
            await app.plugin(DoubleCycleA.self)
            await app.plugin(DoubleCycleB.self)
            #expect(app.diagnose(.cycles).diagnostics.map(\.code) == [.circularDependency])
        }
    }

    @Test
    func servicesDeclaredInOtherRealmsDoNotFormACycle() async {
        await withTestApp { app, _ in
            await app.isolate(AKey.self, label: "a").plugin(CycleA.self)
            await app.isolate(BKey.self, label: "b").plugin(CycleB.self)
            #expect(app.diagnose(.cycles).diagnostics.isEmpty)
        }
    }

    @Test
    func requiringItsOwnServiceIsACycle() async {
        await withTestApp { app, _ in
            await app.plugin(RequiresItself.self)
            let report = app.diagnose(.cycles)
            #expect(report.diagnostics.map(\.code) == [.circularDependency])
            #expect(report.diagnostics.map(\.message) == ["RequiresItself → RequiresItself"])
            #expect(report.diagnostics.first?.plugins == [app.snapshot().plugins[0].id])
        }
    }

    @Test
    func optionallyUsingItsOwnServiceIsNotACycle() async {
        await withTestApp { app, _ in
            await app.plugin(OptionallyUsesItself.self)
            #expect(app.diagnose(.cycles).diagnostics.isEmpty)
        }
    }

    @Test
    func cycleFoundInBothGraphsIsReportedOnce() {
        let (first, second) = (PluginID(ForkID(rawValue: 1)), PluginID(ForkID(rawValue: 2)))
        let slotA = Slot(service: AKey.id, realm: Slot.sharedRealm)
        let slotB = Slot(service: BKey.id, realm: Slot.sharedRealm)
        var visitor = GraphVisitor()
        for (id, slot) in [(first, slotA), (second, slotB)] {
            visitor.visit(PluginInfo(
                id: id, name: "P", status: .active, parent: nil, provides: [slot], isHalted: false
            ))
        }
        for (id, slot, provider) in [(first, slotB, second), (second, slotA, first)] {
            visitor.visit(DependencyInfo(
                plugin: id, slot: slot, isRequired: true, isAvailable: true, provider: provider
            ))
        }
        #expect(visitor.makeDiagnostics().map(\.plugins) == [[first, second]])
    }

    @Test
    func topologicalOrderPutsProvidersFirst() async {
        await withTestApp { app, _ in
            await app.plugin(NeedsB.self)
            await app.plugin(AToB.self)
            await app.plugin(ProvidesA.self)
            let snapshot = app.snapshot()
            let builder = DependencyGraphBuilder(
                plugins: snapshot.plugins,
                dependencies: snapshot.dependencies
            )
            let providersFirst = Array(snapshot.plugins.map(\.id).reversed())
            #expect(builder.declaredGraph().topologicalOrder == providersFirst)
            #expect(builder.runtimeGraph().topologicalOrder == providersFirst)
        }
    }

    @Test
    func cyclicGraphHasNoTopologicalOrder() async {
        await withTestApp { app, _ in
            await app.plugin(CycleA.self)
            await app.plugin(CycleB.self)
            let snapshot = app.snapshot()
            let builder = DependencyGraphBuilder(
                plugins: snapshot.plugins,
                dependencies: snapshot.dependencies
            )
            #expect(builder.declaredGraph().topologicalOrder == nil)
            #expect(builder.runtimeGraph().topologicalOrder != nil)
        }
    }
}
