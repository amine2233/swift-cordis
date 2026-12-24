import CordisTesting
import Testing
@testable import CordisDiagnostics
@testable import CordisKernel

@CordisActor
@Suite
struct MetricsTests {
    @Test
    func referenceGraphIsCounted() async {
        await withTestApp { app, _ in
            await app.plugin(ProvidesA.self)
            await app.plugin(NeedsA.self)
            await app.plugin(UsesA.self)
            await app.plugin(NeedsB.self)
            await app.plugin(Failing.self)
            #expect(
                app.metrics()
                    == Metrics(
                        pendingPlugins: 1,
                        loadingPlugins: 0,
                        activePlugins: 3,
                        failedPlugins: 1,
                        disposedPlugins: 0,
                        haltedPlugins: 0,
                        slots: 1,
                        requiredDependencies: 2,
                        optionalDependencies: 1,
                        missingDependencies: 1,
                        pluginsPerRealm: ["shared": 4]
                    )
            )
        }
    }

    @Test
    func emptyGraphCountsNothing() async {
        await withTestApp { app, _ in
            #expect(
                app.metrics()
                    == Metrics(
                        pendingPlugins: 0,
                        loadingPlugins: 0,
                        activePlugins: 0,
                        failedPlugins: 0,
                        disposedPlugins: 0,
                        haltedPlugins: 0,
                        slots: 0,
                        requiredDependencies: 0,
                        optionalDependencies: 0,
                        missingDependencies: 0,
                        pluginsPerRealm: [:]
                    )
            )
        }
    }

    @Test
    func everyStatusHasItsOwnCount() {
        // A different count per status, so that swapped properties cannot go unnoticed.
        let statuses: [(status: Fork.Status, count: Int)] = [
            (.pending, 1), (.loading, 2), (.active, 3), (.failed("boom"), 4), (.disposed, 5)
        ]
        var visitor = MetricsVisitor()
        var nextID = 0
        for (status, count) in statuses {
            for _ in 0 ..< count {
                nextID += 1
                visitor.visit(
                    PluginInfo(
                        id: PluginID(ForkID(rawValue: nextID)),
                        name: "P",
                        status: status,
                        parent: nil,
                        provides: [],
                        isHalted: false
                    )
                )
            }
        }
        let metrics = visitor.makeMetrics()
        #expect(metrics.pendingPlugins == 1)
        #expect(metrics.loadingPlugins == 2)
        #expect(metrics.activePlugins == 3)
        #expect(metrics.failedPlugins == 4)
        #expect(metrics.disposedPlugins == 5)
        #expect(metrics.pluginsPerRealm.isEmpty)
    }

    @Test
    func haltedPluginIsAlsoCountedAsFailed() async {
        await withTestApp { app, _ in
            await app.plugin(Looping.self)
            await app.plugin(CycleB.self)
            let metrics = app.metrics()
            #expect(metrics.haltedPlugins == 1)
            #expect(metrics.failedPlugins == 1)
        }
    }

    @Test
    func missingOptionalDependencyIsCountedAsMissing() async {
        await withTestApp { app, _ in
            await app.plugin(UsesA.self)
            let metrics = app.metrics()
            #expect(metrics.requiredDependencies == 0)
            #expect(metrics.optionalDependencies == 1)
            #expect(metrics.missingDependencies == 1)
        }
    }

    @Test
    func pluginCountsOncePerRealmAndRootNever() async throws {
        try await withTestApp { app, _ in
            let tenant = app.isolate(AKey.self, label: "tenant")
            try await tenant.provide(AKey.self, 1)
            try await app.isolate(CKey.self, label: "root only").provide(CKey.self, 1)
            #expect(app.metrics().pluginsPerRealm.isEmpty)

            await tenant.plugin(AToB.self)
            let metrics = app.metrics()
            #expect(metrics.slots == 3)
            #expect(metrics.pluginsPerRealm == ["tenant": 1, "shared": 1])
        }
    }

    @Test
    func publishingWithoutDeclaringCountsInTheRealm() async {
        await withTestApp { app, _ in
            await app.isolate(AKey.self, label: "tenant").plugin(PublishesUndeclaredA.self)
            #expect(app.metrics().pluginsPerRealm == ["tenant": 1])
        }
    }
}
