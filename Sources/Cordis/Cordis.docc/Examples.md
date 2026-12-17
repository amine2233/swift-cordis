# Examples

Recipes covering each part of the model. `Sources/CordisDemo/main.swift` runs all of them.

## A domain service on top of another

```swift
enum UserRepositoryPlugin: Plugin {
    static let inject = Inject(required: [DatabaseKey.self], optional: [LoggerKey.self])

    static func apply(_ ctx: Context, config: Void) async throws {
        let db = try ctx.require(DatabaseKey.self)
        try await ctx.provide(UserRepositoryKey.self, UserRepository(db: db))
        ctx.logger?.info("UserRepository ready on '\(db.label)'")
    }
}
```

Swapping the database restarts the repository, and everything that injects the repository, automatically.

## A feature reacting to events

```swift
struct UserSignedUp: Event { let name: String }

enum WelcomeFeature: Plugin {
    static let inject = Inject(required: [UserRepositoryKey.self])

    static func apply(_ ctx: Context, config: Void) async throws {
        let users = try ctx.require(UserRepositoryKey.self)
        ctx.on(UserSignedUp.self) { event in users.create(event.name) }
    }
}

await app.emit(UserSignedUp(name: "Amine"))
```

The listener disappears with the plugin: after the repository is unplugged, `emit` reaches nobody.

## Hot swap and unplug

```swift
let db = await app.plugin(InMemoryDatabasePlugin.self, "sqlite")
await db.update("postgres")   // dependents: stop, start again on the new instance
await db.dispose()            // dependents: back to .pending
```

## One database per tenant

```swift
for tenant in ["acme", "globex"] {
    let scoped = app
        .isolate(DatabaseKey.self, label: tenant)
        .isolate(UserRepositoryKey.self, label: tenant)
    await scoped.plugin(InMemoryDatabasePlugin.self, "db-\(tenant)")
    await scoped.plugin(UserRepositoryPlugin.self)
}
```

The same plugins run twice, each wired to its tenant's database.

## Sub-plugins

```swift
enum Feature: Plugin {
    static func apply(_ ctx: Context, config: Void) async throws {
        await ctx.plugin(WelcomeFeature.self)   // lifetime bound to Feature
    }
}
```

Disposing `Feature` disposes `WelcomeFeature` with it.

## Observing the graph

```swift
app.on(PluginStatusChanged.self) { print("\($0.plugin) → \($0.status)") }
app.on(ServiceChanged.self) { print("\($0.slot) available: \($0.isAvailable)") }
```

## A pluggable iOS, iPadOS and macOS app

[`Examples/CordisShowcase`](https://github.com/amine2233/swift-cordis/tree/main/Examples/CordisShowcase)
is a SwiftUI app whose host starts empty: plugins install their own navigation destinations, settings
sections and catalog entries, and disposing a plugin removes them with its scope. It needs iOS 18 or
macOS 15. The contracts live in the example's `CordisAppKit` target, not in the library.

**Destination (tab or sidebar row).** No matching "remove" call:

```swift
enum WeatherFeature: FeaturePlugin {
    static let inject = Inject(required: [NavigationKey.self, SettingsRegistryKey.self])

    static func apply(_ ctx: Context, config: Config) async throws {
        try await ctx.installDestination(Destination(descriptor) { WeatherScreenModel(city: config.city) })
        try await ctx.installSettings(SettingsSection(descriptor, fields: Config.fields))
    }
}
```

**Typed settings.** A change builds a new `Config` and hot-reconfigures with `PluginHandle.update`:

```swift
struct Config: FeatureConfiguration {
    static let city = SettingField.text("city", title: "City", default: "Paris")
    static var fields: [SettingField] { [city] }
    var city: String
    init(values: SettingsValues) { city = values[Self.city].stringValue }
}
```

**Search catalog.** A tiny always-loaded plugin lists each feature; the feature itself is loaded as
its child when the user adds it:

```swift
enum CatalogListing<F: FeaturePlugin>: Plugin {
    static var inject: Inject { Inject(required: [FeatureCatalogKey.self]) }

    static func apply(_ ctx: Context, config: Void) async throws {
        try await ctx.listFeature(F.self)
    }
}
```
