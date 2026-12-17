# Build a pluggable iOS / iPadOS / macOS app with Cordis

A reference architecture on top of [swift-cordis](../../README.md): the app is an empty host, and
**every screen, settings section and catalog entry is installed by the plugin that owns it**.
Load a plugin and its destination appears; dispose it and it goes away with its scope. There is no
"remove" call anywhere.

Requires Swift 6.2+ and **iOS 18 / macOS 15** (the library itself stays at iOS 17 / macOS 14).

## Run it

| Platform | How |
|---|---|
| macOS | `swift run ShowcaseApp` here, or open `Package.swift` in Xcode and run the `ShowcaseApp` scheme on *My Mac*. |
| iPhone / iPad | A SwiftPM executable is not an iOS app bundle. Create an *App* project in Xcode (iOS 18), add this folder as a local package, link `CordisAppKit`, `CordisAppKitUI` and `ShowcaseFeatures`, and replace the app file with the one below. |
| Linux | `swift build && swift test`. Everything except the SwiftUI views builds and is tested. |

```swift
import CordisAppKit
import CordisAppKitUI
import ShowcaseFeatures
import SwiftUI

@main
struct HostApp: App {
    @State private var session = PluggableAppSession(launch: Self.launch)

    private static func launch() async throws -> PluggableApp {
        try await Showcase.launch(platform: .current)
    }

    var body: some Scene {
        WindowGroup { PluggableAppView(session: session) }
    }
}
```

## Targets

| Target | Contents | Depends on |
|---|---|---|
| `CordisAppKit` | Contracts, host plugins, registries, plugin manager, view models, Search / Plugins / Settings screen plugins. Foundation only. | `Cordis` |
| `CordisAppKitUI` | SwiftUI rendering of the host. | `CordisAppKit` |
| `ShowcaseFeatures` | The sample features, their SwiftUI views and the manifest. | both above |
| `ShowcaseApp` | The `@main` entry. | `ShowcaseFeatures` |

To build your own app, keep the first two and write feature plugins.

```mermaid
flowchart TB
    root["Composition root<br/>PluggableApp.launch"]
    subgraph hosts["Host plugins (empty lists)"]
        nav[NavigationHost]
        set[SettingsHost]
        cat[CatalogHost]
        mgr[PluginManagerHost]
    end
    subgraph features["Feature plugins"]
        listing["CatalogListing&lt;F&gt;<br/>(always loaded)"]
        feature["F<br/>(loaded when enabled)"]
    end
    ui["SwiftUI<br/>@MainActor view models"]

    root -->|picks implementations| hosts
    root -->|loads the manifest| listing
    listing -->|installs entry| cat
    mgr -->|enable / update / dispose| feature
    listing -->|parent scope of| feature
    feature -->|installDestination| nav
    feature -->|installSettings| set
    nav & set & cat & mgr -->|AsyncStream| ui
```

Plugins see only protocols, published as `ServiceKey`s (`NavigationKey`, `SettingsRegistryKey`,
`FeatureCatalogKey`, `PluginManagerKey`, `SettingsStoreKey`, …). Concrete types are picked in
`PluggableApp.launch` and `Showcase`.

## Write a feature

```swift
public enum HelloFeature: FeaturePlugin {
    public struct Config: FeatureConfiguration {
        static let name = SettingField.text("name", title: "Name", default: "world")
        public static var fields: [SettingField] { [name] }
        public var name: String
        public init(values: SettingsValues) { name = values[Self.name].stringValue }
    }

    public nonisolated static let descriptor = FeatureDescriptor(
        id: "hello", name: "Hello", summary: "Says hello", keywords: ["greeting"],
        systemImage: "hand.wave", order: 60
    )

    public static let inject = Inject(required: [NavigationKey.self, SettingsRegistryKey.self])

    public static func apply(_ ctx: Context, config: Config) async throws {
        let name = config.name
        try await ctx.installDestination(Destination(descriptor) { HelloScreen(name: name) })
        try await ctx.installSettings(SettingsSection(descriptor, fields: Config.fields))
    }
}

@MainActor
public final class HelloScreen: DestinationScreen {
    public let name: String
    public init(name: String) { self.name = name }
}

extension HelloScreen: ViewProviding {          // in a file that imports SwiftUI
    public func makeView() -> some View { Text("Hello \(name)") }
}
```

Then add `.feature(HelloFeature.self)` to your manifest (see `Showcase.plugins`). Nothing in the host
changes.

## Requirements mapped to Cordis

| Behaviour | Cordis concept |
|---|---|
| Plugins install their own destinations and settings | `ctx.installDestination` / `ctx.installSettings` register an `onDispose` teardown |
| Headless plugins (Notes Store) | A plugin that only `provide`s a service |
| Add a feature from the search bar | `ctx.plugin(F.self, config)` as a child of the feature's catalog listing |
| Enable / disable | `ctx.plugin` / `handle.dispose()`; the enabled set is persisted and restored |
| Live status (pending, active, failed) | `PluginHandle.status` and `PluginStatusChanged` |
| Dependencies (Notes and Stats need Notes Store) | `Inject(required:)`: disable the store and both go pending, losing their destinations |
| Settings hot-reconfigure | `handle.update(config)`; an equal config restarts nothing |
| Invalid input (empty city) | `Plugin.validate` rejects before teardown; the value is not saved |
| Failure (Weather's "Simulate outage") | A throwing `apply` rolls back the scope; "Reset settings" recovers |
| Timer | `ctx.every`, cancelled with the plugin; `ClockKey` makes it testable |
| Notes badge | `ctx.follow(stream)` plus `InstalledDestination.setBadge` |
| Platform availability (Inspector, Mac only) | `FeatureDescriptor.platforms`; the host skips the destination elsewhere |

## Adaptive navigation

| Device | Rendering |
|---|---|
| iPhone | Bottom `TabView` (the system adds *More* when it runs out of room) |
| iPad | `TabView` with `.sidebarAdaptable` and one `TabSection` per `NavigationSection` |
| Mac | `NavigationSplitView` sidebar, plus a `Settings` scene fed by the installed sections |

## Concurrency

The graph and all services live on `@CordisActor`; view models are `@MainActor @Observable` and
receive `Sendable` snapshots through `AsyncStream` (`Broadcaster`). The plugin manager runs one
operation at a time, because actor reentrancy would otherwise let a disable overtake an enable, and
batches registry publications so that restarting a plugin never makes its destination blink out.

## Limits

- Plugins are compiled into the app. "Add a feature" loads a bundled plugin; it downloads no code.
- A reconfigured plugin is restarted, so its screen state (e.g. the elapsed time of the timer) resets.
  Data that must survive goes in a repository, like the notes.
- Do not call `PluginManager` from a plugin's `apply` or teardown: it would wait for itself.
