import CordisKernel
import CordisTesting
import Testing
@testable import CordisDiagnostics

@CordisActor
@Suite
struct ValidateTests {
    @Test
    func cleanGraphDoesNotThrow() async throws {
        try await withTestApp { app, _ in
            await app.plugin(ProvidesA.self)
            await app.plugin(NeedsA.self)
            try app.validate()
        }
    }

    @Test
    func missingRequiredServiceThrowsTheFullReport() async throws {
        try await withTestApp { app, _ in
            await app.plugin(NeedsA.self)
            let error = try #require(throws: DiagnosticsValidationFailed.self) { try app.validate() }
            #expect(error.report.errors.map(\.code) == [.missingRequiredService])
            #expect(error.report.warnings.map(\.code) == [.pendingPlugin])
            #expect(error.description.contains("AKey"))
            #expect(error.description == ConsoleFormatter().format(error.report))
        }
    }

    @Test
    func pendingWarningAloneDoesNotThrow() async throws {
        try await withTestApp { app, _ in
            await app.plugin(NeedsA.self)
            #expect(app.diagnose(.status).warnings.map(\.code) == [.pendingPlugin])
            try app.validate(.status)
        }
    }

    @Test
    func pluginThatHasNotReactedYetDoesNotThrow() async throws {
        try await withTestApp { app, _ in
            await app.plugin(NeedsA.self)
            var codes: [[DiagnosticCode]] = []
            app.on(ServiceChanged.self) { event in
                guard event.isAvailable else { return }

                codes.append(app.diagnose().diagnostics.map(\.code))
                #expect(throws: Never.self) { try app.validate() }
            }
            try await app.provide(AKey.self, 1)
            #expect(codes == [[.pendingPlugin]])
        }
    }

    @Test
    func onlyErrorsInTheRequestedScopeThrow() async throws {
        try await withTestApp { app, _ in
            await app.plugin(NeedsA.self)
            try app.validate(.cycles)
            #expect(throws: DiagnosticsValidationFailed.self) { try app.validate(.dependencies) }
        }
    }

    @Test
    func validatingHasNoSideEffect() async {
        await withTestApp { app, events in
            await app.plugin(CycleA.self)
            await app.plugin(CycleB.self)
            await app.isolate(AKey.self, label: "tenant").plugin(ProvidesA.self)
            let before = app.snapshot()
            let eventCount = events.all.count

            #expect(throws: DiagnosticsValidationFailed.self) { try app.validate() }

            let after = app.snapshot()
            #expect(events.all.count == eventCount)
            #expect(after.plugins.map(\.status) == before.plugins.map(\.status))
            #expect(after.slots.map(\.generation) == before.slots.map(\.generation))
        }
    }
}
