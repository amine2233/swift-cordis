import CordisKernel
import CordisTesting
import Testing
@testable import CordisDiagnostics

@CordisActor
@Suite
struct DependencyGraphExportTests {
    private static let classDefinitions = """
        classDef pending fill:#fef08a,stroke:#a16207,color:#000000
        classDef loading fill:#bfdbfe,stroke:#1d4ed8,color:#000000
        classDef active fill:#bbf7d0,stroke:#15803d,color:#000000
        classDef failed fill:#fecaca,stroke:#b91c1c,color:#000000
        classDef disposed fill:#e5e7eb,stroke:#4b5563,color:#000000
        classDef external fill:#ffffff,stroke:#4b5563,color:#000000
        classDef missing fill:#ffffff,stroke:#b91c1c,color:#000000
    """

    private func loadReferenceGraph(in app: Context) async {
        await app.plugin(ProvidesA.self)
        await app.plugin(NeedsA.self)
        await app.plugin(UsesA.self)
        await app.plugin(NeedsB.self)
        await app.plugin(Failing.self)
    }

    @Test
    func referenceGraphExportsToMermaid() async {
        await withTestApp { app, _ in
            await loadReferenceGraph(in: app)
            let expected = """
            graph LR
                p0["ProvidesA (active)"]:::active
                p1["NeedsA (active)"]:::active
                p2["UsesA (active)"]:::active
                p3["NeedsB (pending)"]:::pending
                p4["Failing (failed)"]:::failed
                m0["missing: BKey (realm shared)"]:::missing
                p1 -->|"AKey (realm shared)"| p0
                p2 -.->|"AKey (realm shared)"| p0
                p3 -->|"BKey (realm shared)"| m0
                classDef pending fill:#fef08a,stroke:#a16207,color:#000000
                classDef loading fill:#bfdbfe,stroke:#1d4ed8,color:#000000
                classDef active fill:#bbf7d0,stroke:#15803d,color:#000000
                classDef failed fill:#fecaca,stroke:#b91c1c,color:#000000
                classDef disposed fill:#e5e7eb,stroke:#4b5563,color:#000000
                classDef external fill:#ffffff,stroke:#4b5563,color:#000000
                classDef missing fill:#ffffff,stroke:#b91c1c,color:#000000
            """
            #expect(app.dependencyGraph() == expected)
            #expect(app.dependencyGraph(format: .mermaid) == expected)
        }
    }

    @Test
    func referenceGraphExportsToGraphviz() async {
        await withTestApp { app, _ in
            await loadReferenceGraph(in: app)
            #expect(
                app.dependencyGraph(format: .graphviz) == """
                digraph {
                    rankdir=LR;
                    node [shape=box, style=filled];
                    p0 [label="ProvidesA (active)", fillcolor="#bbf7d0", color="#15803d"];
                    p1 [label="NeedsA (active)", fillcolor="#bbf7d0", color="#15803d"];
                    p2 [label="UsesA (active)", fillcolor="#bbf7d0", color="#15803d"];
                    p3 [label="NeedsB (pending)", fillcolor="#fef08a", color="#a16207"];
                    p4 [label="Failing (failed)", fillcolor="#fecaca", color="#b91c1c"];
                    m0 [label="missing: BKey (realm shared)", fillcolor="#ffffff", color="#b91c1c"];
                    p1 -> p0 [label="AKey (realm shared)", style=solid];
                    p2 -> p0 [label="AKey (realm shared)", style=dashed];
                    p3 -> m0 [label="BKey (realm shared)", style=solid];
                }
                """
            )
        }
    }

    @Test
    func servicesProvidedByRootShareOneRootNode() async throws {
        try await withTestApp { app, _ in
            try await app.provide(AKey.self, 1)
            await app.plugin(NeedsA.self)
            await app.plugin(UsesA.self)
            #expect(
                app.dependencyGraph() == """
                graph LR
                    p0["NeedsA (active)"]:::active
                    p1["UsesA (active)"]:::active
                    root["root"]:::external
                    p0 -->|"AKey (realm shared)"| root
                    p1 -.->|"AKey (realm shared)"| root
                \(Self.classDefinitions)
                """
            )
            #expect(
                app.dependencyGraph(format: .graphviz) == """
                digraph {
                    rankdir=LR;
                    node [shape=box, style=filled];
                    p0 [label="NeedsA (active)", fillcolor="#bbf7d0", color="#15803d"];
                    p1 [label="UsesA (active)", fillcolor="#bbf7d0", color="#15803d"];
                    root [label="root", fillcolor="#ffffff", color="#4b5563"];
                    p0 -> root [label="AKey (realm shared)", style=solid];
                    p1 -> root [label="AKey (realm shared)", style=dashed];
                }
                """
            )
        }
    }

    @Test
    func missingNodesAreSharedPerSlotAndSplitPerRealm() async {
        await withTestApp { app, _ in
            await app.plugin(NeedsA.self)
            await app.plugin(NeedsA.self)
            await app.isolate(AKey.self, label: "tenant").plugin(NeedsA.self)
            #expect(
                app.dependencyGraph() == """
                graph LR
                    p0["NeedsA (pending)"]:::pending
                    p1["NeedsA (pending)"]:::pending
                    p2["NeedsA (pending)"]:::pending
                    m0["missing: AKey (realm shared)"]:::missing
                    m1["missing: AKey (realm tenant)"]:::missing
                    p0 -->|"AKey (realm shared)"| m0
                    p1 -->|"AKey (realm shared)"| m0
                    p2 -->|"AKey (realm tenant)"| m1
                \(Self.classDefinitions)
                """
            )
            #expect(
                app.dependencyGraph(format: .graphviz) == """
                digraph {
                    rankdir=LR;
                    node [shape=box, style=filled];
                    p0 [label="NeedsA (pending)", fillcolor="#fef08a", color="#a16207"];
                    p1 [label="NeedsA (pending)", fillcolor="#fef08a", color="#a16207"];
                    p2 [label="NeedsA (pending)", fillcolor="#fef08a", color="#a16207"];
                    m0 [label="missing: AKey (realm shared)", fillcolor="#ffffff", color="#b91c1c"];
                    m1 [label="missing: AKey (realm tenant)", fillcolor="#ffffff", color="#b91c1c"];
                    p0 -> m0 [label="AKey (realm shared)", style=solid];
                    p1 -> m0 [label="AKey (realm shared)", style=solid];
                    p2 -> m1 [label="AKey (realm tenant)", style=solid];
                }
                """
            )
        }
    }

    @Test
    func differentKeysWithTheSameNameGetTheirOwnMissingNodes() async {
        await withTestApp { app, _ in
            await app.plugin(NeedsBothSameNames.self)
            let lines = app.dependencyGraph().split(separator: "\n").map(String.init)
            #expect(
                lines.filter { $0.hasSuffix(":::missing") } == [
                    "    m0[\"missing: SameNameKey (realm shared)\"]:::missing",
                    "    m1[\"missing: SameNameKey (realm shared)\"]:::missing"
                ]
            )
        }
    }

    @Test
    func duplicateNamesAndParallelDependenciesStayDistinct() async {
        await withTestApp { app, _ in
            await app.plugin(ProvidesAAndC.self)
            await app.plugin(NeedsAUsesC.self)
            await app.plugin(NeedsAUsesC.self)
            #expect(
                app.dependencyGraph() == """
                graph LR
                    p0["ProvidesAAndC (active)"]:::active
                    p1["NeedsAUsesC (active)"]:::active
                    p2["NeedsAUsesC (active)"]:::active
                    p1 -->|"AKey (realm shared)"| p0
                    p1 -.->|"CKey (realm shared)"| p0
                    p2 -->|"AKey (realm shared)"| p0
                    p2 -.->|"CKey (realm shared)"| p0
                \(Self.classDefinitions)
                """
            )
            #expect(
                app.dependencyGraph(format: .graphviz) == """
                digraph {
                    rankdir=LR;
                    node [shape=box, style=filled];
                    p0 [label="ProvidesAAndC (active)", fillcolor="#bbf7d0", color="#15803d"];
                    p1 [label="NeedsAUsesC (active)", fillcolor="#bbf7d0", color="#15803d"];
                    p2 [label="NeedsAUsesC (active)", fillcolor="#bbf7d0", color="#15803d"];
                    p1 -> p0 [label="AKey (realm shared)", style=solid];
                    p1 -> p0 [label="CKey (realm shared)", style=dashed];
                    p2 -> p0 [label="AKey (realm shared)", style=solid];
                    p2 -> p0 [label="CKey (realm shared)", style=dashed];
                }
                """
            )
        }
    }

    @Test
    func specialCharactersAreEscapedInNodesAndEdges() async {
        await withTestApp { app, _ in
            await app.isolate(AKey.self, label: "`\\\n#\"").plugin(SpecialName.self)
            #expect(
                app.dependencyGraph() == #"""
                graph LR
                    p0["a#35;b#38;c#34;d#60;e#62;f\g h (pending)"]:::pending
                    m0["missing: AKey (realm #96;\ #35;#34;)"]:::missing
                    p0 -->|"AKey (realm #96;\ #35;#34;)"| m0
                \#(Self.classDefinitions)
                """#
            )
            #expect(
                app.dependencyGraph(format: .graphviz) == #"""
                digraph {
                    rankdir=LR;
                    node [shape=box, style=filled];
                    p0 [label="a#b&c\"d<e>f\\g h (pending)", fillcolor="#fef08a", color="#a16207"];
                    m0 [label="missing: AKey (realm `\\ #\")", fillcolor="#ffffff", color="#b91c1c"];
                    p0 -> m0 [label="AKey (realm `\\ #\")", style=solid];
                }
                """#
            )
        }
    }

    @Test
    func quoteCarryingACombiningMarkIsStillEscaped() async {
        await withTestApp { app, _ in
            await app.isolate(AKey.self, label: "\"\u{301}").plugin(NeedsA.self)
            #expect(app.dependencyGraph().contains("(realm #34;\u{301})"))
            #expect(app.dependencyGraph(format: .graphviz).contains("(realm \\\"\u{301})"))
        }
    }

    @Test
    func emptyGraphOnlyHasTheFixedLines() async {
        await withTestApp { app, _ in
            #expect(app.dependencyGraph() == "graph LR\n\(Self.classDefinitions)")
            #expect(
                app.dependencyGraph(format: .graphviz) == """
                digraph {
                    rankdir=LR;
                    node [shape=box, style=filled];
                }
                """
            )
        }
    }

    @Test
    func exportingIsStableAndHasNoSideEffect() async {
        await withTestApp { app, events in
            await loadReferenceGraph(in: app)
            let before = app.snapshot()
            let eventCount = events.all.count

            #expect(app.dependencyGraph() == app.dependencyGraph())
            #expect(app.dependencyGraph(format: .graphviz) == app.dependencyGraph(format: .graphviz))
            #expect(app.metrics() == app.metrics())

            let after = app.snapshot()
            #expect(events.all.count == eventCount)
            #expect(after.plugins.map(\.status) == before.plugins.map(\.status))
            #expect(after.slots.map(\.generation) == before.slots.map(\.generation))
        }
    }
}
