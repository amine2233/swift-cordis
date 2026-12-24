import CordisKernel

enum AKey: ServiceKey { typealias Value = Int }
enum BKey: ServiceKey { typealias Value = Int }
enum CKey: ServiceKey { typealias Value = Int }

enum FirstModule {
    enum SameNameKey: ServiceKey { typealias Value = Int }
}

enum SecondModule {
    enum SameNameKey: ServiceKey { typealias Value = Int }
}

/// Requires B, provides A.
enum CycleA: Plugin {
    static let inject = Inject(required: [BKey.self])
    static let provides = [AKey.id]
    static func apply(_ ctx: Context, config: Void) async throws {
        try await ctx.provide(AKey.self, 1)
    }
}

/// Requires A, provides B.
enum CycleB: Plugin {
    static let inject = Inject(required: [AKey.self])
    static let provides = [BKey.id]
    static func apply(_ ctx: Context, config: Void) async throws {
        try await ctx.provide(BKey.self, 1)
    }
}

/// Like `CycleB`, but also depends on `CycleA` through a second service.
enum DoubleCycleB: Plugin {
    static let inject = Inject(required: [AKey.self], optional: [CKey.self])
    static let provides = [BKey.id]
    static func apply(_ ctx: Context, config: Void) async throws {}
}

enum DoubleCycleA: Plugin {
    static let inject = Inject(required: [BKey.self])
    static let provides = [AKey.id, CKey.id]
    static func apply(_ ctx: Context, config: Void) async throws {}
}

/// Declares A and optionally uses B, without publishing anything.
enum OptionalCycleA: Plugin {
    static let inject = Inject(optional: [BKey.self])
    static let provides = [AKey.id]
    static func apply(_ ctx: Context, config: Void) async throws {}
}

enum RequiresItself: Plugin {
    static let inject = Inject(required: [AKey.self])
    static let provides = [AKey.id]
    static func apply(_ ctx: Context, config: Void) async throws {}
}

enum OptionallyUsesItself: Plugin {
    static let inject = Inject(optional: [AKey.self])
    static let provides = [AKey.id]
    static func apply(_ ctx: Context, config: Void) async throws {}
}

enum ProvidesA: Plugin {
    static let provides = [AKey.id]
    static func apply(_ ctx: Context, config: Void) async throws {
        try await ctx.provide(AKey.self, 1)
    }
}

/// Declares A but never publishes it.
enum DeclaresA: Plugin {
    static let provides = [AKey.id]
    static func apply(_ ctx: Context, config: Void) async throws {}
}

enum NeedsA: Plugin {
    static let inject = Inject(required: [AKey.self])
    static func apply(_ ctx: Context, config: Void) async throws {}
}

/// Middle of the chain `NeedsB` → `AToB` → `ProvidesA`.
enum AToB: Plugin {
    static let inject = Inject(required: [AKey.self])
    static let provides = [BKey.id]
    static func apply(_ ctx: Context, config: Void) async throws {
        try await ctx.provide(BKey.self, 1)
    }
}

enum NeedsB: Plugin {
    static let inject = Inject(required: [BKey.self])
    static func apply(_ ctx: Context, config: Void) async throws {}
}

enum UsesA: Plugin {
    static let inject = Inject(optional: [AKey.self])
    static func apply(_ ctx: Context, config: Void) async throws {}
}

enum NeedsFirstSameName: Plugin {
    static let inject = Inject(required: [FirstModule.SameNameKey.self])
    static func apply(_ ctx: Context, config: Void) async throws {}
}

/// Injects two different keys that print the same name.
enum NeedsBothSameNames: Plugin {
    static let inject = Inject(required: [
        FirstModule.SameNameKey.self, SecondModule.SameNameKey.self
    ])
    static func apply(_ ctx: Context, config: Void) async throws {}
}

enum ProvidesAAndC: Plugin {
    static let provides = [AKey.id, CKey.id]
    static func apply(_ ctx: Context, config: Void) async throws {
        try await ctx.provide(AKey.self, 1)
        try await ctx.provide(CKey.self, 1)
    }
}

enum NeedsAUsesC: Plugin {
    static let inject = Inject(required: [AKey.self], optional: [CKey.self])
    static func apply(_ ctx: Context, config: Void) async throws {}
}

/// Publishes A without declaring it in `provides`.
enum PublishesUndeclaredA: Plugin {
    static func apply(_ ctx: Context, config: Void) async throws {
        try await ctx.provide(AKey.self, 1)
    }
}

/// Its name contains characters that are special in Mermaid or DOT.
enum SpecialName: Plugin {
    static let name = "a#b&c\"d<e>f\\g\nh"
    static let inject = Inject(required: [AKey.self])
    static func apply(_ ctx: Context, config: Void) async throws {}
}

enum Failing: Plugin {
    struct Boom: Error {}
    static func apply(_ ctx: Context, config: Void) async throws {
        throw Boom()
    }
}

/// Together with `CycleB`, restarts forever: publishes A before B exists.
enum Looping: Plugin {
    static let inject = Inject(optional: [BKey.self])
    static let provides = [AKey.id]
    static func apply(_ ctx: Context, config: Void) async throws {
        try await ctx.provide(AKey.self, 1)
    }
}
