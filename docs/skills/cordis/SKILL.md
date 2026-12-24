---
name: cordis
description: Use when implementing, reviewing, or extending code that uses the swift-cordis package — plugins, services, dependency injection, isolation/realms, event zones, interceptors, timers, declarative loading, testing, or dependency diagnostics. Covers the full public API of Cordis, CordisKernel, CordisLoader, CordisTesting and CordisDiagnostics with runnable examples.
---

# Cordis

Cordis is a Swift 6 plugin runtime. An app is a graph of plugins that provide and consume typed services. When a service appears, changes or disappears, the plugins that inject it start, restart or stop on their own, and everything a plugin registered is undone when it unloads.

Import only the module you need:

| Module | Import it for |
|---|---|
| `Cordis` | Application and plugin code. Re-exports `CordisKernel` and adds `ServicePlugin` and timers. |
| `CordisKernel` | The core alone: contexts, plugins, services, events, snapshots. |
| `CordisLoader` | Loading plugins from string keys and JSON. Re-exports `Cordis`. |
| `CordisTesting` | Test targets only: `withTestApp`, `ManualClock`, `settle(until:)`. |
| `CordisDiagnostics` | Explaining what is missing or wrong in a graph. |

How to read the examples:

- Each Swift block is a complete file. It may use the types from Setup and from other blocks in the same section.
- Each `example…()` function is an entry point. Call it with `try await` from a `main.swift`.
- A `text` block shows exactly what the example above it prints.

## Setup

The examples share this small domain, modelled on `Sources/CordisDemo/main.swift`.

```swift
import Cordis

@CordisActor
protocol Logger: AnyObject { func info(_ message: String) }

@CordisActor
protocol Database: AnyObject {
    var label: String { get }
    func save(_ key: String, _ value: String)
    func load(_ key: String) -> String?
}

@CordisActor
final class UserRepository {
    private let db: any Database
    init(db: any Database) {
        self.db = db
    }

    func create(_ name: String) {
        db.save("user:\(name)", name)
    }

    func find(_ name: String) -> String? {
        db.load("user:\(name)")
    }

    var backend: String {
        db.label
    }
}

enum LoggerKey: ServiceKey { typealias Value = any Logger }
enum DatabaseKey: ServiceKey { typealias Value = any Database }
enum UserRepositoryKey: ServiceKey { typealias Value = UserRepository }

extension Context {
    var logger: (any Logger)? {
        self[LoggerKey.self]
    }

    var database: (any Database)? {
        self[DatabaseKey.self]
    }

    var users: UserRepository? {
        self[UserRepositoryKey.self]
    }
}

@CordisActor
final class ConsoleLogger: Logger {
    let prefix: String
    init(prefix: String) {
        self.prefix = prefix
    }

    func info(_ message: String) {
        print("\(prefix) \(message)")
    }
}

@CordisActor
final class InMemoryDatabase: Database {
    let label: String
    private var storage: [String: String] = [:]
    init(label: String) {
        self.label = label
    }

    func save(_ key: String, _ value: String) {
        storage[key] = value
    }

    func load(_ key: String) -> String? {
        storage[key]
    }
}

enum ConsoleLoggerPlugin: ServicePlugin {
    typealias Key = LoggerKey
    typealias Config = String
    static func make(_ ctx: Context, config: String) async throws -> any Logger {
        ConsoleLogger(prefix: config)
    }
}

enum InMemoryDatabasePlugin: ServicePlugin {
    typealias Key = DatabaseKey
    typealias Config = String
    static func make(_ ctx: Context, config: String) async throws -> any Database {
        InMemoryDatabase(label: config)
    }
}

enum UserRepositoryPlugin: ServicePlugin {
    typealias Key = UserRepositoryKey
    static let inject = Inject(required: [DatabaseKey.self])
    static func make(_ ctx: Context, config: Void) async throws -> UserRepository {
        UserRepository(db: try ctx.require(DatabaseKey.self))
    }
}
```

## 1. Core concepts

Read [`docs/ARCHITECTURE.md`](../../ARCHITECTURE.md) for the full model. In short:

**Plugin.** Everything is a plugin: features, services, adapters, even the app shell. A plugin is a type, usually a caseless `enum`, with a static `apply(_:config:)` that registers side effects through the context it receives. You never write the matching "unregister" code.

**Context.** `Context` is the only API a plugin sees. It provides and reads services, loads sub-plugins, listens to events and registers teardowns. Methods such as `isolate`, `zone` and `intercept` return a derived context and leave the original unchanged.

**Scope.** The time axis. Everything registered through a context belongs to its `Scope`, and is torn down in reverse order (LIFO) when that scope is disposed. Each run of a plugin gets a fresh scope. Derived contexts share the scope of the context they came from.

**Slot and realm.** The space axis. A `Slot` is the address of a service instance: which service, in which realm. One slot has one provider at a time. The default realm is `shared`; `isolate` points a key at another one.

**ServiceKey.** The typed identity of a service, like SwiftUI's `EnvironmentKey`. The key type names the service and its `Value` is the type you get back, usually a protocol so that implementations can be swapped.

## 2. Defining a service key and a plugin

Declare a key as a caseless `enum` with a `Value`. A plugin then has:

- `inject`: the services it needs. Defaults to `.none`.
- `Config`: what the caller passes in. Defaults to `Void`. A plain `Plugin` infers it from the signature of `apply`.
- `apply(_:config:)`: registers everything through `ctx`.
- `provides`: the services it publishes. This is metadata for diagnostics only and publishes nothing by itself.

```swift
import Cordis

@CordisActor
final class Greeter {
    private let greeting: String
    init(greeting: String) {
        self.greeting = greeting
    }

    func greet(_ name: String) -> String {
        "\(greeting), \(name)!"
    }
}

enum GreeterKey: ServiceKey { typealias Value = Greeter }

enum GreeterPlugin: Plugin {
    static let inject = Inject(required: [LoggerKey.self])
    static let provides = [GreeterKey.id]

    static func apply(_ ctx: Context, config: String) async throws {
        let logger = try ctx.require(LoggerKey.self)
        try await ctx.provide(GreeterKey.self, Greeter(greeting: config))
        logger.info("greeter ready")
    }
}

@CordisActor
func exampleGreeter() async throws {
    let app = Context.root()
    await app.plugin(ConsoleLoggerPlugin.self, "[app]")
    await app.plugin(GreeterPlugin.self, "Hello")

    let greeter = try app.require(GreeterKey.self)
    print(greeter.greet("Amine"))
    await app.dispose()
}
```

```text
[app] greeter ready
Hello, Amine!
```

## 3. `ServicePlugin`

Use `ServicePlugin` when a plugin's only job is to provide one service. Name the `Key`, return the value from `make(_:config:)`, and the protocol supplies the rest:

- `apply` calls `make`, then provides the result under `Key`.
- `provides` is derived as `[Key.id]`, so diagnostics know about the service.

A non-`Void` config needs an explicit `typealias Config = …`. Without it the code does not compile. `inject`, `name` and `validate(config:)` work as in any plugin.

```swift
import Cordis

@CordisActor
final class Cache {
    let capacity: Int
    init(capacity: Int) {
        self.capacity = capacity
    }
}

enum CacheKey: ServiceKey { typealias Value = Cache }

enum CachePlugin: ServicePlugin {
    typealias Key = CacheKey
    typealias Config = Int

    static func make(_ ctx: Context, config: Int) async throws -> Cache {
        ctx.onDispose { print("cache released") }
        return Cache(capacity: config)
    }
}

@CordisActor
func exampleServicePlugin() async throws {
    let app = Context.root()
    let cache = await app.plugin(CachePlugin.self, 100)
    print("provides: \(CachePlugin.provides)")
    print("capacity: \(try app.require(CacheKey.self).capacity)")

    await cache.dispose()
    print("available: \(app[CacheKey.self] != nil)")
    await app.dispose()
}
```

```text
provides: [CacheKey]
capacity: 100
cache released
available: false
```

## 4. `Context.root()` and composition

`Context.root()` creates a new, independent graph. Load plugins with `ctx.plugin(MyPlugin.self, config)`, or `ctx.plugin(MyPlugin.self)` when `Config` is `Void`. Loading from inside `apply` makes a sub-plugin, which is unloaded with its parent.

`plugin` never throws. It returns a `PluginHandle`:

- `.status` is `pending`, `loading`, `active`, `failed(String)` or `disposed`.
- `.update(_:)` validates a new config, then restarts the plugin with it. It returns an `UpdateOutcome`: `.applied`, `.rejected(error)` (validation threw, or the plugin is disposed) or `.unchanged`. `.applied` means the config was accepted, not that `apply` succeeded, so read `.status` for that.
- `.dispose()` unloads the plugin and everything it registered.

`.unchanged` needs an active plugin and an `Equatable` config equal to the last one applied. A config that is not `Equatable` always restarts.

```swift
import Cordis

@CordisActor
func exampleComposition() async throws {
    let app = Context.root()
    let users = await app.plugin(UserRepositoryPlugin.self)
    print("without a database: \(users.status)")

    let db = await app.plugin(InMemoryDatabasePlugin.self, "sqlite")
    print("with a database: \(users.status)")

    if case .applied = await db.update("postgres") {
        print("swapped: \(db.status), users now on \(app.users?.backend ?? "nil")")
    }
    if case .unchanged = await db.update("postgres") {
        print("same config: nothing restarted")
    }

    await db.dispose()
    print("database unloaded: \(db.status), users \(users.status)")
    await app.dispose()
    print("app disposed: users \(users.status)")
}
```

```text
without a database: pending
with a database: active
swapped: active, users now on postgres
same config: nothing restarted
database unloaded: disposed, users pending
app disposed: users disposed
```

## 5. `Inject`

`Inject` declares which services drive a plugin's lifecycle:

| | Service missing | Service appears | Service replaced | Service disappears |
|---|---|---|---|---|
| `required` | stays `pending` | starts | restarts | stops, back to `pending` |
| `optional` | runs without it | restarts | restarts | restarts without it |

Declare every service that `apply` reads. Reading an undeclared one works if it happens to exist, but the plugin will not react when it changes.

```swift
import Cordis

enum AuditPlugin: Plugin {
    static let inject = Inject(required: [DatabaseKey.self], optional: [LoggerKey.self])

    static func apply(_ ctx: Context, config: Void) async throws {
        let db = try ctx.require(DatabaseKey.self)
        print("  audit starts: db=\(db.label), logger=\(ctx.logger != nil)")
        ctx.onDispose { print("  audit stops") }
    }
}

@CordisActor
func exampleInject() async throws {
    let app = Context.root()
    let audit = await app.plugin(AuditPlugin.self)
    print("nothing available: \(audit.status)")

    print("load the required database")
    let db = await app.plugin(InMemoryDatabasePlugin.self, "sqlite")
    print("load the optional logger")
    let logger = await app.plugin(ConsoleLoggerPlugin.self, "[app]")
    print("unload the optional logger")
    await logger.dispose()
    print("still \(audit.status)")
    print("unload the required database")
    await db.dispose()
    print("back to \(audit.status)")
    await app.dispose()
}
```

```text
nothing available: pending
load the required database
  audit starts: db=sqlite, logger=false
load the optional logger
  audit stops
  audit starts: db=sqlite, logger=true
unload the optional logger
  audit stops
  audit starts: db=sqlite, logger=false
still active
unload the required database
  audit stops
back to pending
```

## 6. Providing and reading services

- `try await ctx.provide(Key.self, value)` publishes a value until the context's scope is disposed.
- `try ctx.require(Key.self)` returns the value or throws `CordisError.missingService`. Use it for required services.
- `ctx[Key.self]` returns an optional. Use it for optional services.
- A mixin is a computed property in `extension Context` that wraps the subscript, so callers write `ctx.counter`. Add one per key, next to the key.

```swift
import Cordis

@CordisActor
final class Counter {
    private(set) var value = 0
    func increment() {
        value += 1
    }
}

enum CounterKey: ServiceKey { typealias Value = Counter }

extension Context {
    var counter: Counter? {
        self[CounterKey.self]
    }
}

@CordisActor
func exampleServices() async throws {
    let app = Context.root()
    print("before: \(app[CounterKey.self] == nil ? "nil" : "available")")
    do {
        _ = try app.require(CounterKey.self)
    } catch {
        print("require: \(error)")
    }

    try await app.provide(CounterKey.self, Counter())
    try app.require(CounterKey.self).increment()
    app.counter?.increment()
    print("value: \(app.counter?.value ?? 0)")
    await app.dispose()
}
```

```text
before: nil
require: Service CounterKey is not available in this context
value: 2
```

## 7. `ctx.update(_:_:)`

There are two ways to change a running service, and they affect dependents differently:

- `try await ctx.update(Key.self) { $0.… }` mutates the published value in place. Dependents do not restart and no `ServiceChanged` is emitted. They see the new value when they read the slot again, or straight away if they hold a reference type.
- `await handle.update(newConfig)` restarts the provider with a new config. It publishes a new instance, so every dependent restarts.

Only the context that published the value can update it. Any other context, including one derived from it, gets `CordisError.notPublished`.

```swift
import Cordis

struct Theme { var accent: String }
enum ThemeKey: ServiceKey { typealias Value = Theme }
struct AccentPicked: Event { let accent: String }

enum ThemePlugin: Plugin {
    static let provides = [ThemeKey.id]

    static func apply(_ ctx: Context, config: String) async throws {
        try await ctx.provide(ThemeKey.self, Theme(accent: config))
        ctx.on(AccentPicked.self) { event in
            do {
                try await ctx.update(ThemeKey.self) { $0.accent = event.accent }
            } catch {
                print("  theme not updated: \(error)")
            }
        }
    }
}

enum HeaderPlugin: Plugin {
    static let inject = Inject(required: [ThemeKey.self])

    static func apply(_ ctx: Context, config: Void) async throws {
        print("  header starts with \(try ctx.require(ThemeKey.self).accent)")
    }
}

@CordisActor
func exampleUpdate() async throws {
    let app = Context.root()
    print("load")
    let theme = await app.plugin(ThemePlugin.self, "blue")
    await app.plugin(HeaderPlugin.self)

    print("ctx.update")
    await app.emit(AccentPicked(accent: "green"))
    print("  accent is now \(app[ThemeKey.self]?.accent ?? "nil"), header not restarted")

    print("PluginHandle.update")
    await theme.update("red")
    await app.dispose()
}
```

```text
load
  header starts with blue
ctx.update
  accent is now green, header not restarted
PluginHandle.update
  header starts with red
```

## 8. Isolation / realms

`ctx.isolate(Key.self, label:)` returns a child context in which that key resolves to another realm. Plugins loaded through the child inherit the mapping.

- **Shared realm:** the same `label` always means the same realm, wherever `isolate` is called in the graph.
- **Anonymous realm:** without a label, each call creates a new private realm. Keep the returned context, because calling `isolate` again without a label creates another realm.

Isolate every key that must differ. A key you leave out still resolves to the parent's realm. The child shares its parent's scope, so it has no lifetime of its own.

```swift
import Cordis

@CordisActor
func exampleTenants() async throws {
    let app = Context.root()
    for tenant in ["acme", "globex"] {
        let scoped = app
            .isolate(DatabaseKey.self, label: tenant)
            .isolate(UserRepositoryKey.self, label: tenant)
        await scoped.plugin(InMemoryDatabasePlugin.self, "db-\(tenant)")
        await scoped.plugin(UserRepositoryPlugin.self)
    }

    let acme = app.isolate(UserRepositoryKey.self, label: "acme")
    let globex = app.isolate(UserRepositoryKey.self, label: "globex")
    acme.users?.create("wile")
    globex.users?.create("hank")
    for (name, tenant) in [("acme", acme), ("globex", globex)] {
        let wile = tenant.users?.find("wile") ?? "nil"
        let hank = tenant.users?.find("hank") ?? "nil"
        print("\(name) on \(tenant.users?.backend ?? "nil"): wile=\(wile), hank=\(hank)")
    }
    print("shared realm has users: \(app.users != nil)")
    await app.dispose()
}
```

```text
acme on db-acme: wile=wile, hank=nil
globex on db-globex: wile=nil, hank=hank
shared realm has users: false
```

An anonymous realm suits a private instance, such as a scratch database:

```swift
import Cordis

@CordisActor
func exampleAnonymousRealm() async throws {
    let app = Context.root()
    let scratch = app.isolate(DatabaseKey.self)
    try await app.provide(DatabaseKey.self, InMemoryDatabase(label: "main"))
    try await scratch.provide(DatabaseKey.self, InMemoryDatabase(label: "scratch"))

    print("app: \(app.database?.label ?? "nil")")
    print("scratch: \(scratch.database?.label ?? "nil")")
    print("another anonymous realm: \(app.isolate(DatabaseKey.self).database?.label ?? "nil")")
    await app.dispose()
}
```

```text
app: main
scratch: scratch
another anonymous realm: nil
```

## 9. Events

Any value type can be an `Event`. `ctx.on(MyEvent.self) { … }` subscribes and `await ctx.emit(event)` calls each listener in turn, returning when all have finished. Dispatch uses the concrete type.

Listeners are removed when their context is disposed. To stop earlier, call the `Disposable` that `on` returns. The kernel emits `ServiceChanged`, `PluginStatusChanged`, `PluginFailed` and `TeardownFailed`, which you can listen to the same way.

```swift
import Cordis

struct UserSignedUp: Event { let name: String }

enum WelcomeFeature: Plugin {
    static func apply(_ ctx: Context, config: Void) async throws {
        ctx.on(UserSignedUp.self) { event in
            print("  welcome \(event.name)")
        }
    }
}

@CordisActor
func exampleEvents() async throws {
    let app = Context.root()
    let welcome = await app.plugin(WelcomeFeature.self)
    print("emit Amine")
    await app.emit(UserSignedUp(name: "Amine"))

    await welcome.dispose()
    print("emit Ghost after dispose")
    await app.emit(UserSignedUp(name: "Ghost"))
    print("nobody heard it")
    await app.dispose()
}
```

```text
emit Amine
  welcome Amine
emit Ghost after dispose
nobody heard it
```

## 10. Zones

`ctx.zone("label")` returns a child context in a zone nested under the current one. Zones only decide which listeners hear an event:

- A listener registered in a zone hears events emitted from that zone or its descendants.
- A listener with no zone is global and hears everything.
- An event emitted from no zone reaches only global listeners.

Zones are independent of the other two axes. A scope decides how long something lives and a realm decides which service instance a key resolves to; a zone changes neither. Plugins loaded through a zoned context inherit its zone.

Zones are a routing convenience, **not an authorization boundary**: any code holding a context can create or emit into any zone, and a global listener hears every zone.

```swift
import Cordis

struct MessagePosted: Event { let text: String }

@CordisActor
func exampleZones() async throws {
    let app = Context.root()
    let sales = app.zone("sales")
    let support = app.zone("support")
    app.on(MessagePosted.self) { print("  global heard \($0.text)") }
    sales.on(MessagePosted.self) { print("  sales heard \($0.text)") }
    support.on(MessagePosted.self) { print("  support heard \($0.text)") }

    print("emit from sales")
    await sales.emit(MessagePosted(text: "new lead"))
    print("emit from sales/emea")
    await sales.zone("emea").emit(MessagePosted(text: "new EMEA lead"))
    print("emit from no zone")
    await app.emit(MessagePosted(text: "maintenance"))
    await app.dispose()
}
```

```text
emit from sales
  global heard new lead
  sales heard new lead
emit from sales/emea
  global heard new EMEA lead
  sales heard new EMEA lead
emit from no zone
  global heard maintenance
```

## 11. Intercept / layers

`ctx.intercept(Key.self) { value in … }` returns a child context that wraps the value each time `provide` is called for that key through it, or through a context or plugin derived from it. Use it for logging, caching or metrics around a service you don't own.

- **Order:** the first-registered layer is the outermost, so its code runs first.
- **Not retroactive:** a value that is already provided stays as it is, and adding a layer restarts nothing. Register layers before loading the provider.
- The wrapped value is what goes in the slot, so every reader of that slot gets it, not only the derived context.

```swift
import Cordis

@CordisActor
final class TracingDatabase: Database {
    private let name: String
    private let base: any Database
    init(name: String, base: any Database) {
        self.name = name
        self.base = base
    }

    var label: String {
        base.label
    }

    func save(_ key: String, _ value: String) {
        print("  \(name) save \(key)")
        base.save(key, value)
    }

    func load(_ key: String) -> String? {
        base.load(key)
    }
}

@CordisActor
func exampleIntercept() async throws {
    let app = Context.root()
    let layered = app
        .intercept(DatabaseKey.self) { TracingDatabase(name: "first layer", base: $0) }
        .intercept(DatabaseKey.self) { TracingDatabase(name: "second layer", base: $0) }
    await layered.plugin(InMemoryDatabasePlugin.self, "sqlite")

    print("save through two layers")
    app.database?.save("user:1", "Amine")
    print("stored: \(app.database?.load("user:1") ?? "nil")")

    _ = app.intercept(DatabaseKey.self) { TracingDatabase(name: "late layer", base: $0) }
    print("save after adding a late layer")
    app.database?.save("user:2", "Michel")
    await app.dispose()
}
```

```text
save through two layers
  first layer save user:1
  second layer save user:1
stored: Amine
save after adding a late layer
  first layer save user:2
  second layer save user:2
```

## 12. Effects and manual teardown

For resources Cordis does not manage, tie the cleanup to the context:

- `try await ctx.effect { … }` runs the setup now and returns a `Disposable`. The closure returns the teardown.
- `ctx.onDispose { … }` registers a teardown only, and returns nothing.
- `Disposer` is the teardown type: `@CordisActor () async throws -> Void`.
- `Disposable` is a handle. Call it, as in `await handle()`, to tear down early. A second call does nothing, and `isDisposed` tells whether it has run. It has no public initializer; you get one from `effect`, `on` or a timer.

Teardowns run in reverse order of registration.

Known limitation: on a context that is already disposed, `onDispose` runs its teardown in a separate `Task`, so its order is not guaranteed. `effect` awaits the teardown before returning.

```swift
import Cordis

@CordisActor
final class FileWatcher {
    private let path: String
    init(path: String) {
        self.path = path
        print("watching \(path)")
    }

    func stop() {
        print("stopped \(path)")
    }
}

@CordisActor
func watch(_ path: String) -> Disposer {
    let watcher = FileWatcher(path: path)
    return { watcher.stop() }
}

@CordisActor
func exampleEffects() async throws {
    let app = Context.root()
    app.onDispose { print("registered first, runs last") }
    let config = try await app.effect { watch("config.json") }
    try await app.effect { watch("users.json") }
    try await app.effect { watch("themes.json") }

    await config()
    await config()
    print("config.json handle disposed: \(config.isDisposed)")

    print("dispose the app")
    await app.dispose()
}
```

```text
watching config.json
watching users.json
watching themes.json
stopped config.json
config.json handle disposed: true
dispose the app
stopped themes.json
stopped users.json
registered first, runs last
```

## 13. Timers

`Cordis` adds two timers to `Context`:

- `try await ctx.after(.seconds(5)) { … }` runs the body once.
- `try await ctx.every(.seconds(5)) { … }` runs it repeatedly. The first run comes after one interval.

Both are cancelled when the context is disposed, which includes plugin restarts and updates, and disposal waits for a running body to finish. Both return a `Disposable` to cancel sooner. Bodies cannot throw.

The `clock` parameter defaults to `ContinuousClock()`:

```swift
import Cordis

@CordisActor
func exampleTimers() async throws {
    let app = Context.root()
    let reminder = try await app.after(.seconds(60)) { print("never printed") }
    try await app.after(.milliseconds(10)) { print("fired once") }

    await reminder()
    print("reminder cancelled: \(reminder.isDisposed)")
    try await Task.sleep(for: .milliseconds(300))
    await app.dispose()
}
```

```text
reminder cancelled: true
fired once
```

Take the clock as config when a plugin has timers, so tests can drive it with `ManualClock` from `CordisTesting`:

```swift
import Cordis
import CordisTesting

struct Heartbeat: Event {}

enum HeartbeatPlugin: Plugin {
    static func apply(_ ctx: Context, config: any Clock<Duration>) async throws {
        try await ctx.every(.seconds(1), clock: config) {
            await ctx.emit(Heartbeat())
        }
    }
}

@CordisActor
func exampleManualClock() async throws {
    let app = Context.root()
    let clock = ManualClock()
    var beats = 0
    app.on(Heartbeat.self) { _ in beats += 1 }
    let heartbeat = await app.plugin(HeartbeatPlugin.self, clock)

    for second in 1 ... 2 {
        await settle { clock.sleeperCount == 1 }
        clock.advance(by: .seconds(1))
        await settle { beats == second }
        print("after \(second)s: \(beats) beats")
    }

    await heartbeat.dispose()
    clock.advance(by: .seconds(10))
    print("after dispose: \(beats) beats, \(clock.sleeperCount) sleeping timers")
    await app.dispose()
}
```

```text
after 1s: 1 beats
after 2s: 2 beats
after dispose: 2 beats, 0 sleeping timers
```

## 14. Failure model

A failure stays inside the plugin that caused it. The rest of the graph keeps running.

| What happens | Result |
|---|---|
| `apply` throws | Everything it registered is rolled back, the status becomes `.failed`, and `PluginFailed(plugin:error:)` is emitted. |
| `validate(config:)` throws during `PluginHandle.update(_:)` | `update` returns `.rejected(error)` and the running instance is untouched. |
| Two contexts provide the same slot | The second `provide` throws `CordisError.serviceConflict`, so the second plugin fails. |
| A teardown throws | `TeardownFailed(plugin:error:)` is emitted and the remaining teardowns still run. |

Put cheap checks on the config's shape in `validate(config:)`. It is static and gets no context. It runs only for `update`, **not** for the first `ctx.plugin(…)` call, so `apply` must still cope with a bad initial config.

`plugin` doesn't throw, so watch `PluginFailed` or check `.status`. Register the listener before loading plugins.

```swift
import Cordis

struct InvalidPoolSize: Error {}
struct TooManyConnections: Error { let limit: Int }

enum PooledDatabasePlugin: Plugin {
    static let provides = [DatabaseKey.id]

    static func validate(config: Int) throws {
        guard config > 0 else { throw InvalidPoolSize() }
    }

    static func apply(_ ctx: Context, config: Int) async throws {
        try await ctx.provide(DatabaseKey.self, InMemoryDatabase(label: "pool of \(config)"))
        ctx.onDispose { print("  closed pool of \(config)") }
        guard config <= 100 else { throw TooManyConnections(limit: 100) }
    }
}

@CordisActor
func examplePluginFailed() async throws {
    let app = Context.root()
    app.on(PluginFailed.self) { print("  PluginFailed: \($0.plugin), \($0.error)") }
    let pool = await app.plugin(PooledDatabasePlugin.self, 10)
    print("loaded: \(pool.status)")

    print("update to 0")
    if case let .rejected(error) = await pool.update(0) {
        print("  rejected: \(error)")
        print("  still \(pool.status) with \(app.database?.label ?? "nil")")
    }

    print("update to 500")
    if case .applied = await pool.update(500) {
        print("  applied, but \(pool.status)")
        print("  database available: \(app.database != nil)")
    }

    print("update to 20")
    await pool.update(20)
    print("  recovered: \(pool.status) with \(app.database?.label ?? "nil")")
    print("dispose the app")
    await app.dispose()
}
```

```text
loaded: active
update to 0
  rejected: InvalidPoolSize()
  still active with pool of 10
update to 500
  closed pool of 10
  closed pool of 500
  PluginFailed: PooledDatabasePlugin, TooManyConnections(limit: 100)
  applied, but failed("TooManyConnections(limit: 100)")
  database available: false
update to 20
  recovered: active with pool of 20
dispose the app
  closed pool of 20
```

A provider conflict and a failing teardown:

```swift
import Cordis

struct FlushFailed: Error {}

enum MetricsSinkPlugin: Plugin {
    static func apply(_ ctx: Context, config: Void) async throws {
        ctx.onDispose { print("socket closed") }
        ctx.onDispose { throw FlushFailed() }
    }
}

@CordisActor
func exampleConflictAndTeardown() async throws {
    let app = Context.root()
    app.on(PluginFailed.self) { event in
        if case let CordisError.serviceConflict(slot, owner) = event.error {
            print("conflict on \(slot), already provided by \(owner)")
        }
    }
    app.on(TeardownFailed.self) { print("TeardownFailed: \($0.plugin), \($0.error)") }

    await app.plugin(InMemoryDatabasePlugin.self, "first")
    await app.plugin(InMemoryDatabasePlugin.self, "second")
    print("database: \(app.database?.label ?? "nil")")

    let sink = await app.plugin(MetricsSinkPlugin.self)
    await sink.dispose()
    print("sink: \(sink.status)")
    await app.dispose()
}
```

```text
conflict on DatabaseKey, already provided by InMemoryDatabasePlugin
database: first
TeardownFailed: MetricsSinkPlugin, FlushFailed()
socket closed
sink: disposed
```

## 15. Restart-loop protection

A plugin can end up restarting itself through others. The usual cause is a dependency cycle through an optional injection: A optionally injects B's service while B requires A's. Each start of A restarts B, which republishes its service and restarts A again.

After 32 consecutive rounds the kernel halts one plugin in the loop. It stops the plugin, sets its status to `.failed`, and emits `PluginFailed` with a `RestartLoopDetected` error carrying `plugin` and `rounds`. `PluginInfo.isHalted` is then `true` in a snapshot.

A halted plugin ignores further service changes until you call `update(_:)` on its handle. If the cycle is still there, it will be halted again, so break the cycle first: move the shared part into a third service, or replace one injection with an event. `Tests/CordisKernelTests/RestartLoopTests.swift` has a full reproduction.

A cycle made only of required injections does not loop. Its plugins all stay `pending`, and `diagnose(.cycles)` reports it when they declare `provides`.

## 16. Snapshot / introspection

`ctx.snapshot()` returns a `RuntimeSnapshot`: an immutable copy of the whole graph, whichever context you call it on.

- `plugins: [PluginInfo]` has `id`, `name`, `status`, `parent`, `provides` and `isHalted`, in registration order.
- `slots: [SlotInfo]` has `service`, `realm`, `provider`, `generation` and the typed `slot`, in provision order.
- `dependencies: [DependencyInfo]` has `plugin`, `slot`, `isRequired`, `isAvailable` and `provider`.

A `nil` `parent` or `provider` means root. `PluginID` is opaque, so match it against `plugins` to get a name. Disposed plugins are not listed. A snapshot does not update itself, and its record shapes are provisional.

```swift
import Cordis

@CordisActor
func exampleSnapshot() async throws {
    let app = Context.root()
    try await app.provide(LoggerKey.self, ConsoleLogger(prefix: "[app]"))
    await app.plugin(UserRepositoryPlugin.self)
    await app.isolate(DatabaseKey.self, label: "acme").plugin(InMemoryDatabasePlugin.self, "db-acme")

    let snapshot = app.snapshot()
    for plugin in snapshot.plugins {
        print("plugin \(plugin.name): \(plugin.status), provides \(plugin.provides)")
    }
    for slot in snapshot.slots {
        let provider = snapshot.plugins.first { $0.id == slot.provider }?.name ?? "root"
        print("slot \(slot.service) in realm \(slot.realm): provided by \(provider)")
    }
    for dependency in snapshot.dependencies {
        let kind = dependency.isRequired ? "required" : "optional"
        print("dependency \(dependency.slot): \(kind), available: \(dependency.isAvailable)")
    }
    await app.dispose()
}
```

```text
plugin UserRepositoryPlugin: pending, provides [UserRepositoryKey]
plugin InMemoryDatabasePlugin: active, provides [DatabaseKey@acme]
slot LoggerKey in realm shared: provided by root
slot DatabaseKey in realm acme: provided by InMemoryDatabasePlugin
dependency DatabaseKey: required, available: false
```

## 17. `CordisLoader`

`CordisLoader` loads plugins from data. It is the only place where strings name plugins; everywhere else, use types.

1. Fill a `PluginRegistry`. `register(_:key:)` has one overload for a `Decodable` config, which the entry must then supply as JSON, and one for a `Void` config. A third form, `register(_:key:decode:)`, takes your own decoding closure.
2. Build a `LoadPlan` from entries with a `key`, an optional unique `name` and optional JSON `config` data.
3. Call `plan.validate(against: registry)` to get every `LoaderError` at once: unknown key, duplicate name or invalid config.
4. Call `await ctx.load(plan, registry: registry)`. It validates first, then loads the entries in order and returns one `LoadOutcome` for each.

An invalid plan loads nothing, and every entry is reported as failed. `LoadOutcome.status` is read right after that entry loads, so a plugin listed before its dependency reports `pending` even if it becomes active later.

This is the JSON config for the database entry below:

```json
{ "label": "sqlite", "readOnly": false }
```

```swift
import CordisLoader
import Foundation

enum ConfiguredDatabasePlugin: ServicePlugin {
    struct Config: Decodable {
        let label: String
        let readOnly: Bool
    }

    typealias Key = DatabaseKey

    static func make(_ ctx: Context, config: Config) async throws -> any Database {
        InMemoryDatabase(label: config.readOnly ? "\(config.label) (read-only)" : config.label)
    }
}

@CordisActor
func exampleLoader() async throws {
    var registry = PluginRegistry()
    registry.register(UserRepositoryPlugin.self, key: "users")
    registry.register(ConfiguredDatabasePlugin.self, key: "database")

    let json = Data(#"{ "label": "sqlite", "readOnly": false }"#.utf8)
    let plan = LoadPlan(entries: [
        .init(key: "users"),
        .init(key: "database", name: "main-db", config: json)
    ])
    print("plan errors: \(plan.validate(against: registry).count)")

    let app = Context.root()
    for outcome in await app.load(plan, registry: registry) {
        print("\(outcome.key) (\(outcome.name ?? "unnamed")): \(outcome.status)")
    }
    print("users now on \(app.users?.backend ?? "nil")")

    let broken = LoadPlan(entries: [.init(key: "users"), .init(key: "databse")])
    for error in broken.validate(against: registry) {
        print("broken plan: \(error)")
    }
    await app.dispose()
}
```

```text
plan errors: 0
users (unnamed): pending
database (main-db): active
users now on sqlite
broken plan: Entry 1: no plugin registered under key 'databse'
```

Known limitations: `LoadPlan` is not `Decodable`, so decode your own manifest type and map it to entries. `load` returns statuses rather than handles, so you can't update or dispose a loaded plugin individually.

## 18. `CordisTesting`

Link `CordisTesting` from test targets only.

- `withTestApp { ctx, events in … }` runs the body on a fresh root context, always disposes it, and returns the recorded events, including those from teardown.
- `RecordedEvents` captures `PluginFailed`, `PluginStatusChanged`, `ServiceChanged` and `TeardownFailed`. Read them with `.all`, `.ofType(_:)`, or `.failures` for the two failure types. It doesn't record your own events, so subscribe to those yourself.
- `ManualClock` moves only when you call `advance(by:)`. `sleeperCount` is the number of tasks sleeping on it.
- `settle(until:)` yields until a condition holds, up to 10,000 times, and returns whether it did. Use it instead of `Task.sleep`.

Wait for the timer to be asleep before advancing the clock, or the advance may come too early. Assign the result of `settle` to a `let` before `#expect`; calling it with a trailing closure inside the macro may not compile.

```swift
import Cordis
import CordisTesting
import Testing

struct Polled: Event {}

enum PollerPlugin: Plugin {
    static let inject = Inject(required: [DatabaseKey.self])

    static func apply(_ ctx: Context, config: ManualClock) async throws {
        try await ctx.every(.seconds(1), clock: config) {
            await ctx.emit(Polled())
        }
    }
}

struct Boom: Error {}

enum FailingPlugin: Plugin {
    static func apply(_ ctx: Context, config: Void) async throws {
        throw Boom()
    }
}

@CordisActor
@Suite
struct PollerTests {
    @Test
    func pollsOnlyWhileLoaded() async throws {
        let clock = ManualClock()
        let events = await withTestApp { ctx, events in
            var polls = 0
            ctx.on(Polled.self) { _ in polls += 1 }
            let poller = await ctx.plugin(PollerPlugin.self, clock)
            #expect(poller.status == .pending)

            await ctx.plugin(InMemoryDatabasePlugin.self, "test")
            #expect(poller.status == .active)

            let isAsleep = await settle { clock.sleeperCount == 1 }
            #expect(isAsleep)
            clock.advance(by: .seconds(1))
            let hasPolled = await settle { polls == 1 }
            #expect(hasPolled)

            await poller.dispose()
            #expect(clock.sleeperCount == 0)
            #expect(events.failures.isEmpty)
        }

        let pollerStatuses = events.ofType(PluginStatusChanged.self)
            .filter { $0.plugin == PollerPlugin.name }
            .map(\.status)
        #expect(pollerStatuses == [.loading, .active, .disposed])
        #expect(events.all.contains { $0 is ServiceChanged })
    }

    @Test
    func recordsFailures() async throws {
        let events = await withTestApp { ctx, _ in
            await ctx.plugin(FailingPlugin.self)
        }
        #expect(events.failures.count == 1)
        let error = events.ofType(PluginFailed.self).first?.error
        #expect(error is Boom)
    }
}
```

## 19. `CordisDiagnostics`

`CordisDiagnostics` answers "why is my plugin not running?". It works on demand from one snapshot, covers the whole graph and never changes it. It does not re-export `Cordis`, so import both.

### `diagnose(_:)`

`ctx.diagnose(_:)` returns a `DiagnosticReport`. Its argument is a `Context.DiagnosticScope`, `.all` by default:

| Scope | Finds |
|---|---|
| `.dependencies` | Missing required services (error), missing optional services (warning), several providers for one slot (error) |
| `.cycles` | Required dependency cycles (error), cycles through an optional injection (warning) |
| `.realms` | Missing services that exist, or are declared, in another realm (error if required, otherwise warning) |
| `.status` | Pending plugins (warning), failed or halted plugins (error) |
| `.all` | All of the above, in that order |

On the report:

- `.errors` and `.warnings` filter `.diagnostics` by severity. Each `Diagnostic` has a `severity`, `code`, `message` and `plugins`.
- `.print()` writes a readable summary to stdout, or nothing when there are no diagnostics.
- For another output, implement `DiagnosticFormatter`. `ConsoleFormatter().format(report)` returns the same text as `.print()`.

Declared `provides` feeds the conflict, cycle and realm checks, so set it on plugins that don't use `ServicePlugin`.

Here `UserRepositoryPlugin` requires a database that nobody provides:

```swift
import Cordis
import CordisDiagnostics

@CordisActor
func exampleDiagnose() async throws {
    let app = Context.root()
    await app.plugin(ConsoleLoggerPlugin.self, "[app]")
    await app.plugin(UserRepositoryPlugin.self)

    let report = app.diagnose()
    report.print()
    print("---")
    print("errors: \(report.errors.count)")
    print("warnings: \(report.warnings.count)")
    print("cycles: \(app.diagnose(.cycles).diagnostics.count)")
    await app.dispose()
}
```

```text
Cordis diagnostics: 1 error, 1 warning

Active plugins
  - ConsoleLoggerPlugin

Missing required services
  - error: UserRepositoryPlugin requires DatabaseKey (realm shared), which is not available

Pending plugins
  - warning: UserRepositoryPlugin is waiting for DatabaseKey (realm shared)
---
errors: 1
warnings: 1
cycles: 0
```

### `validate(_:)`

`try ctx.validate(_:)` is an explicit startup check. The kernel never calls it, so call it yourself once every expected plugin is loaded, not after each one. It runs `diagnose(_:)` and throws `DiagnosticsValidationFailed`, which carries the full `report`, if there is at least one error.

Only errors throw; warnings never do. A pending plugin is a warning, but the missing required service that keeps it pending is an error.

```swift
import Cordis
import CordisDiagnostics

@CordisActor
func exampleValidate() async throws {
    let app = Context.root()
    await app.plugin(UserRepositoryPlugin.self)
    do {
        try app.validate()
        print("graph is valid")
    } catch let failure as DiagnosticsValidationFailed {
        for error in failure.report.errors {
            print("startup check failed: \(error.message)")
        }
    }

    try app.validate(.status)
    print("status only: a pending plugin is just a warning")

    await app.plugin(InMemoryDatabasePlugin.self, "sqlite")
    try app.validate()
    print("graph is valid")
    await app.dispose()
}
```

```text
startup check failed: UserRepositoryPlugin requires DatabaseKey (realm shared), which is not available
status only: a pending plugin is just a warning
graph is valid
```

### Custom `RuntimeVisitor`

The built-in checks use the visitor pattern: `RuntimeSnapshot` owns the traversal and each visitor owns one analysis. A `RuntimeVisitor` has three `mutating` methods, one for each record type: `PluginInfo`, `SlotInfo` and `DependencyInfo`. `snapshot.accept(&visitor)` calls them for all plugins, then all slots, then all dependencies, in snapshot order.

Write the visitor as a `struct` that collects state in its `visit` methods, and read the result after `accept` returns. All three methods are required, so leave the ones you don't need empty. Plugins come first, so their names are known by the time dependencies are visited.

```swift
import Cordis
import CordisDiagnostics

struct DependencyCounter: RuntimeVisitor {
    private var names: [PluginID: String] = [:]
    private(set) var countByPlugin: [String: Int] = [:]

    mutating func visit(_ plugin: PluginInfo) {
        names[plugin.id] = plugin.name
        countByPlugin[plugin.name] = 0
    }

    mutating func visit(_ slot: SlotInfo) {}

    mutating func visit(_ dependency: DependencyInfo) {
        guard let name = names[dependency.plugin] else { return }

        countByPlugin[name, default: 0] += 1
    }
}

@CordisActor
func exampleVisitor() async throws {
    let app = Context.root()
    await app.plugin(InMemoryDatabasePlugin.self, "sqlite")
    await app.plugin(UserRepositoryPlugin.self)

    var counter = DependencyCounter()
    app.snapshot().accept(&counter)
    for (name, count) in counter.countByPlugin.sorted(by: { $0.key < $1.key }) {
        print("\(name): \(count)")
    }
    await app.dispose()
}
```

```text
InMemoryDatabasePlugin: 0
UserRepositoryPlugin: 1
```

Known limitation: you can't add a custom visitor to `diagnose(_:)`, and `Diagnostic` has no public initializer. Run your visitor separately and return your own result type.

`dependencyGraph(format:)` and `metrics()` come from PR #24, which was not merged when this skill was written, so they are not covered here.

## 20. Conventions

Follow these when writing Cordis code in this repo. They come from `AGENT.md`, which also asks you to read `docs/ARCHITECTURE.md` before changing anything.

- [ ] **Swift 6 with strict concurrency.** The compiler then catches data races that would break the graph's guarantees.
- [ ] **Every graph mutation goes through `@CordisActor`.** A single serial executor is what makes reactive restarts deterministic.
- [ ] **No fire-and-forget `Task {}` in the kernel.** Event order must stay deterministic, and an unowned task escapes both ordering and teardown. In plugins, use `effect`, `after` or `every` so the work is cancelled with its context.
- [ ] **Swift Testing for new tests** (`import Testing`, `@Test`, `#expect`). The whole suite uses it. Write the test for an invariant before fixing it.
- [ ] **Typed `ServiceKey`s, never strings, outside the loader.** The compiler then checks both the key and the type of its value.
