/// Everything is a plugin: features, services, adapters, even the app shell.
///
///     enum Greeter: Plugin {
///         static let inject = Inject(required: [LoggerKey.self])
///         static func apply(_ ctx: Context, config: String) async throws {
///             try ctx.require(LoggerKey.self).info("Hello \(config)")
///         }
///     }
///
/// `apply` must only *register* side effects through `ctx` (provide, on, effect, plugin…).
/// Anything registered that way is automatically undone when the plugin is unloaded
/// or restarted — you never write a matching "unregister" by hand.
@CordisActor
public protocol Plugin {
    associatedtype Config = Void
    static var name: String { get }
    static var inject: Inject { get }
    /// Services this plugin publishes through its own context, not through an isolated context or a
    /// sub-plugin.
    /// Declarative metadata for diagnostics only: declaring a service here publishes nothing.
    static var provides: [ServiceID] { get }
    @CordisActor
    static func apply(_ ctx: Context, config: Config) async throws
    /// Checks the shape of a config before `update` tears anything down; throw to reject it.
    static func validate(config: Config) throws
}

extension Plugin {
    public static var name: String {
        String(describing: Self.self)
    }

    public static var inject: Inject {
        .none
    }

    /// By default a plugin declares no published service.
    public static var provides: [ServiceID] {
        []
    }

    /// Default validation accepts every config.
    public static func validate(config: Config) throws {}
}

/// Result of `PluginHandle.update`: whether the new config was accepted for application.
public enum UpdateOutcome: Sendable {
    /// The config passed validation and was applied; read `status` for the apply result.
    case applied
    /// Validation threw, or the plugin is already disposed (`CordisError.disposed`);
    /// the instance was left untouched.
    case rejected(any Error)
    /// The plugin is active and the config equals the last applied one, so nothing was restarted.
    case unchanged
}

/// One application of a plugin in a given context (Cordis calls this a "fork").
/// It owns a reactive lifecycle: pending → loading → active, and back,
/// driven by the availability of its injected services.
@CordisActor
public final class Fork {
    public enum Status: Equatable, Sendable {
        case pending // waiting for required services
        case loading // apply() in flight
        case active
        case failed(String)
        case disposed
    }

    public let name: String
    public private(set) var status: Status = .pending

    let inject: Inject
    /// Declared services, read by `Registry.snapshot()` only.
    let provides: [ServiceID]
    let parent: Context
    private let registry: Registry
    private var body: @CordisActor (Context) async throws -> Void
    private var config: Any?
    private var appliedConfig: Any?

    private struct Runtime {
        let context: Context
        let snapshot: [Slot: OccurrenceID?]
    }

    private var runtime: Runtime?
    private var isReconciling = false
    /// Set as soon as `dispose()` starts, before its first suspension point, so that a reentrant
    /// `refresh()` or `reconfigure()` arriving during teardown cannot start the fork again.
    private var isDisposing = false
    /// Set when a restart loop was detected; cleared by `reconfigure` (`PluginHandle.update`).
    private(set) var isHalted = false
    /// The teardown `Context.plugin` registered on the parent scope; released when this fork is
    /// disposed on its own, so repeated load/unload cycles don't accumulate dead registrations.
    var parentRegistration: Disposable?
    private var needsReconcile = false
    private var forceRestart = false

    init(
        name: String,
        inject: Inject,
        provides: [ServiceID],
        parent: Context,
        config: Any? = nil,
        body: @escaping @CordisActor (Context) async throws -> Void
    ) {
        self.config = config
        self.name = name
        self.inject = inject
        self.provides = provides
        self.parent = parent
        self.registry = parent.registry
        self.id = ForkID(rawValue: parent.registry.nextIdentity())
        self.body = body
    }

    let id: ForkID

    /// `false` once `dispose()` has begun: no transition may leave the disposed path after that.
    var isAlive: Bool {
        !isDisposing && status != .disposed
    }

    // MARK: Reactive core

    /// Does this fork react to changes on `slot`?
    func depends(on slot: Slot) -> Bool {
        inject.all.contains { parent.slot(for: $0) == slot }
    }

    /// Current occurrences of every injected slot, or `nil` if a required one is missing.
    /// Slots provided by this very fork are ignored to avoid self-restart loops.
    private func resolve() -> [Slot: OccurrenceID?]? {
        var snapshot: [Slot: OccurrenceID?] = [:]
        for id in inject.required {
            let slot = parent.slot(for: id)
            guard let entry = registry.entry(slot) else { return nil }

            if entry.fork == self.id { continue }
            snapshot[slot] = entry.occurrence
        }
        for id in inject.optional {
            let slot = parent.slot(for: id)
            let entry = registry.entry(slot)
            if entry?.fork == self.id { continue }
            snapshot[slot] = .some(entry?.occurrence)
        }
        return snapshot
    }

    /// Reconcile rounds one `refresh()` may run before the fork is considered stuck in a restart loop.
    /// A dependency cycle (e.g. A optionally injects B's service while B requires A's) otherwise makes
    /// every restart re-trigger the other forever, starving the whole `CordisActor`.
    static let maxReconcileRounds = 32

    /// Serialized, re-entrancy-safe reconciliation (think React reconciler, but for plugins).
    func refresh() async {
        if isHalted { return }
        if isReconciling { needsReconcile = true; return }
        isReconciling = true
        var rounds = 0
        repeat {
            needsReconcile = false
            rounds += 1
            guard rounds <= Self.maxReconcileRounds else {
                await halt(after: rounds - 1)
                break
            }

            await reconcile()
        } while needsReconcile
        isReconciling = false
    }

    /// Stops the fork, marks it failed and reports the loop. It stays halted until reconfigured.
    private func halt(after rounds: Int) async {
        isHalted = true
        await stop()
        guard status != .disposed else { return }

        let error = RestartLoopDetected(plugin: name, rounds: rounds)
        await setStatus(.failed(String(describing: error)))
        await parent.emit(PluginFailed(plugin: name, error: error))
    }

    private func reconcile() async {
        guard isAlive else { return }

        let wanted = resolve()
        switch (runtime, wanted) {
        case (nil, nil):
            await setStatus(.pending)
        case (nil, let snapshot?):
            await start(snapshot)
        case (_?, nil):
            await stop()
            // `stop()` suspends; the fork may have been disposed meanwhile.
            if isAlive { await setStatus(.pending) }
        case let (current?, snapshot?):
            if forceRestart || current.snapshot != snapshot {
                await stop()
                if isAlive { await start(snapshot) }
            }
        }
        forceRestart = false
    }

    private func start(_ snapshot: [Slot: OccurrenceID?]) async {
        let scope = Scope { [registry, name] error in
            await registry.emit(TeardownFailed(plugin: name, error: error))
        }
        let ctx = Context(registry: registry, parent: parent, fork: self, scope: scope)
        runtime = Runtime(context: ctx, snapshot: snapshot)
        await setStatus(.loading)
        do {
            try await body(ctx)
            guard isCurrent(ctx) else { return }

            if status == .loading {
                appliedConfig = config
                await setStatus(.active)
            }
        } catch {
            // Superseded while `apply` was suspended (disposed or stopped): its scope is already
            // rolled back, and an error caused by that teardown is not a plugin failure.
            guard isCurrent(ctx) else { return }

            await stop()
            guard isAlive else { return }

            await setStatus(.failed(String(describing: error)))
            await parent.emit(PluginFailed(plugin: name, error: error))
        }
    }

    /// Whether `ctx` is still the running context of a live fork.
    private func isCurrent(_ ctx: Context) -> Bool {
        isAlive && runtime?.context === ctx
    }

    private func stop() async {
        guard let current = runtime else { return }

        runtime = nil
        await current.context.scope.dispose()
    }

    private func setStatus(_ new: Status) async {
        // `.disposed` is terminal.
        guard new != status, status != .disposed else { return }

        status = new
        await parent.emit(PluginStatusChanged(plugin: name, status: new))
    }

    // MARK: Public controls

    /// Replaces the plugin body (new config) and restarts if running, unless the config equals the last
    /// applied one.
    func reconfigure(
        config: Any,
        _ body: @escaping @CordisActor (Context) async throws -> Void
    ) async throws -> Bool {
        guard isAlive else { throw CordisError.disposed }

        if status == .active, let appliedConfig, isEqual(appliedConfig, config) { return false }

        self.config = config
        self.body = body
        isHalted = false
        forceRestart = true
        await refresh()
        return true
    }

    public func dispose() async {
        guard isAlive else { return }

        isDisposing = true
        await stop()
        await setStatus(.disposed)
        registry.unregister(self)
        if let registration = parentRegistration {
            parentRegistration = nil
            await registration() // already disposed: only drops the parent's handle
        }
    }
}

/// Typed handle returned by `ctx.plugin(...)`.
@CordisActor
public struct PluginHandle<P: Plugin> {
    public let fork: Fork

    public var status: Fork.Status {
        fork.status
    }

    /// Hot-reconfigure: validates the config, then tears the plugin down and re-applies it.
    /// A no-op (`.unchanged`) when the plugin is active and an `Equatable` config equals the last applied
    /// one.
    @discardableResult
    public func update(_ config: P.Config) async -> UpdateOutcome {
        do {
            try P.validate(config: config)
        } catch {
            return .rejected(error)
        }
        do {
            let restarted = try await fork
                .reconfigure(config: config) { ctx in try await P.apply(ctx, config: config) }
            return restarted ? .applied : .unchanged
        } catch {
            return .rejected(error)
        }
    }

    /// Hot-unload: every side effect of this plugin (and its sub-plugins) is rolled back.
    public func dispose() async {
        await fork.dispose()
    }
}

private func isEqual(_ lhs: Any, _ rhs: Any) -> Bool {
    guard let lhs = lhs as? any Equatable else { return false }

    return isEqual(opened: lhs, rhs)
}

private func isEqual<T: Equatable>(opened lhs: T, _ rhs: Any) -> Bool {
    guard let rhs = rhs as? T else { return false }

    return lhs == rhs
}
