import Testing
@testable import CordisKernel

@CordisActor
@Suite
struct HandleDisposalTests {
    @Test
    func disposingAHandleReleasesItsParentRegistration() async {
        let app = Context.root(), probe = Probe()
        let baseline = app.scope.registrationCount

        for _ in 0 ..< 50 {
            let handle = await app.plugin(Consumer.self, probe)
            await handle.dispose()
        }

        #expect(app.scope.registrationCount == baseline)
    }

    @Test
    func disposingTheParentStillDisposesLiveHandles() async {
        let app = Context.root(), probe = Probe()
        let kept = await app.plugin(Consumer.self, probe)
        let dropped = await app.plugin(Consumer.self, probe)
        await dropped.dispose()

        await app.dispose()

        #expect(kept.status == .disposed)
        #expect(dropped.status == .disposed)
    }
}
