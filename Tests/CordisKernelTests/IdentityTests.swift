import Testing
@testable import CordisKernel

enum IdentityKey: ServiceKey { typealias Value = String }

/// Derived contexts (`zone`, `isolate`, `intercept`) are short-lived objects. Ownership of a slot
/// must not depend on their memory address, which the allocator reuses once they are released.
@CordisActor
@Suite
struct IdentityTests {
    @Test
    func releasedDerivedContextDoesNotLendItsOwnershipToANewOne() async throws {
        let app = Context.root()
        try await app.zone("first").provide(IdentityKey.self, "first")

        for index in 0 ..< 200 {
            await #expect(throws: CordisError.self) {
                try await app.zone("other-\(index)").provide(IdentityKey.self, "other-\(index)")
            }
        }
        #expect(app[IdentityKey.self] == "first")
    }

    @Test
    func releasedDerivedContextDoesNotLendUpdateRights() async throws {
        let app = Context.root()
        try await app.zone("first").provide(IdentityKey.self, "first")

        for index in 0 ..< 200 {
            await #expect(throws: CordisError.self) {
                try await app.zone("other-\(index)").update(IdentityKey.self) { $0 = "hijacked" }
            }
        }
        #expect(app[IdentityKey.self] == "first")
    }

    @Test
    func everyContextAndForkHasADistinctIdentity() async {
        let app = Context.root()
        let ids = (0 ..< 100).map { app.zone("z\($0)").id }
        #expect(Set(ids).count == ids.count)

        let first = await app.plugin(Failing.self, Probe())
        let second = await app.plugin(Failing.self, Probe())
        #expect(first.fork.id != second.fork.id)
    }
}
