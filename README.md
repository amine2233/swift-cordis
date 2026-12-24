# swift-cordis

> **Unofficial** Swift 6 port of the [Cordis](https://github.com/cordiverse/cordis) principle
> (the plugin kernel behind Koishi). Not affiliated with the Cordis authors.

Cordis' idea: **everything is a plugin**, and plugins compose along two axes.

| Axis | Question | Mechanism |
|---|---|---|
| Time | What happens when a plugin loads / reloads / unloads? | `Scope`: every side effect registered through a `Context` is undone automatically, LIFO |
| Space | Which instance of a service does a plugin see? | `Slot = (service, realm)` and `ctx.isolate(Key.self, label:)` |
| Reactivity | What if a dependency appears / changes / disappears? | `Fork`: dependents go pending → active, restart, or fall back to pending |

## Modules

- `CordisKernel`: `Scope`, `Fork`, `Registry`, `Context`, `ServiceKey`, `Inject`, events. No sugar.
- `Cordis`: re-exports the kernel and adds `ServicePlugin`.
- `CordisDiagnostics`: `ctx.diagnose()` explains missing services, cycles, realm mismatches, provider conflicts and stuck plugins; `ctx.dependencyGraph(format:)` draws the graph as Mermaid or Graphviz DOT, and `ctx.metrics()` counts plugins, services and dependencies. Opt-in: it is the only module that depends on [SwiftGraph](https://github.com/davecom/SwiftGraph).
- `CordisTesting`: `ManualClock`, `settle(until:)` and `withTestApp` for tests. Add it to test targets only, never to production targets. The API is 0.x and experimental.

## Quickstart

```swift
import Cordis

enum GreetingKey: ServiceKey { typealias Value = String }

enum GreetingPlugin: ServicePlugin {
    typealias Key = GreetingKey
    typealias Config = String
    static func make(_ ctx: Context, config: String) async throws -> String { "hello \(config)" }
}

enum Printer: Plugin {
    static let inject = Inject(required: [GreetingKey.self])
    static func apply(_ ctx: Context, config: Void) async throws {
        print(try ctx.require(GreetingKey.self))
    }
}

@CordisActor func run() async {
    let app = Context.root()
    await app.plugin(Printer.self)                      // pending: no greeting yet
    let greeting = await app.plugin(GreetingPlugin.self, "world")  // Printer starts
    await greeting.update("swift")                      // hot swap: Printer restarts
    await greeting.dispose()                            // Printer back to pending
}
```

Run `swift run cordis-demo` for a seven-scenario walkthrough, including one that covers `CordisDiagnostics`.

## Diagnostics

`CordisDiagnostics` prints what is missing or wrong in a plugin graph, only when you ask:

```swift
import Cordis
import CordisDiagnostics

enum DatabaseKey: ServiceKey { typealias Value = String }
enum CacheKey: ServiceKey { typealias Value = String }

enum DatabasePlugin: Plugin {
    static let inject = Inject(required: [CacheKey.self])
    static let provides = [DatabaseKey.id]              // metadata for diagnostics, publishes nothing
    static func apply(_ ctx: Context, config: Void) async throws {
        try await ctx.provide(DatabaseKey.self, "db")
    }
}

enum CachePlugin: ServicePlugin {                       // `provides` is derived from `Key`
    typealias Key = CacheKey
    static let inject = Inject(required: [DatabaseKey.self])
    static func make(_ ctx: Context, config: Void) async throws -> String { "cache" }
}

@CordisActor func diagnose() async {
    let app = Context.root()
    await app.plugin(DatabasePlugin.self)
    await app.plugin(CachePlugin.self)
    app.diagnose().print()                              // DatabasePlugin → CachePlugin → DatabasePlugin
    app.diagnose(.dependencies).print()                 // or .cycles, .realms, .status
    let isHealthy = app.diagnose().errors.isEmpty       // false; handy in tests
    print(isHealthy)
    print(app.dependencyGraph())                        // Mermaid; or format: .graphviz
    print(app.metrics().pendingPlugins)                 // 2
}
```

A graph with nothing to report prints nothing. Declare `provides` on plugins that publish a service: a pending plugin that
does not declare it cannot be recognised as part of a cycle.

To fail fast at startup, call `validate()` once every plugin is loaded. It is never called for you:

```swift
@CordisActor func start() async throws -> Context {
    let app = Context.root()
    await app.plugin(DatabasePlugin.self)
    await app.plugin(CachePlugin.self)
    try app.validate()                                  // throws here: the two plugins require each other
    return app
}
```

The thrown `DiagnosticsValidationFailed` carries the report and reads as its printed text. Only errors throw, such as a missing
required service or a cycle. Warnings do not: being pending is not an error in itself, but a required service that is not
available is.

## Example app

[`Examples/CordisShowcase`](Examples/CordisShowcase/README.md) is a pluggable iOS / iPadOS / macOS SwiftUI app
(iOS 18, macOS 15): plugins install their own tabs, settings and search entries, and can be enabled or
disabled at runtime. It is a separate package, so it does not affect this one.

Documentation: DocC catalogs in `Sources/Cordis/Cordis.docc` (getting started, examples) and
`Sources/CordisKernel/CordisKernel.docc` (concepts). Internals: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Cordis → Swift

| Cordis | Swift |
|---|---|
| `ctx.plugin(fn, config)` | `await ctx.plugin(P.self, config)` → `PluginHandle<P>` |
| `inject: [...]` | `static let inject = Inject(required:, optional:)` |
| `ctx.provide('db')` | `try await ctx.provide(Key.self, value)` |
| `ctx.db` | `extension Context { var db: ... { self[DBKey.self] } }` |
| `ctx.on` / `ctx.emit` | `ctx.on(E.self) { }` / `await ctx.emit(E())` |
| `ctx.effect` | `try await ctx.effect { …; return { teardown } }` |
| `ctx.on('dispose')` | `ctx.onDispose { }` |
| `ctx.isolate('db')` | `ctx.isolate(Key.self, label:)` |
| `fork.update` / `fork.dispose` | `handle.update(config)` / `handle.dispose()` |
