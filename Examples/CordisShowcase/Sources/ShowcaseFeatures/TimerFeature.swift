import Cordis
import CordisAppKit
import Observation

/// The time source of periodic work.
public enum ClockKey: ServiceKey { public typealias Value = any Clock<Duration> }

/// What the timer shows.
public struct TimerReading: Hashable, Sendable {
    public var elapsedSeconds = 0
    public var isRunning = false
}

/// A stopwatch driven by `ctx.every`.
@CordisActor
public protocol TimerService: AnyObject, Sendable {
    /// The current reading.
    var reading: TimerReading { get }
    /// Starts counting.
    func start()
    /// Stops counting, keeping the elapsed time.
    func pause()
    /// Back to zero.
    func reset()
    /// The current reading followed by every later change.
    func updates() -> AsyncStream<TimerReading>
}

/// The service `TimerFeature` provides.
public enum TimerServiceKey: ServiceKey { public typealias Value = any TimerService }

@CordisActor
final class DefaultTimerService: TimerService {
    private let broadcaster: Broadcaster<TimerReading>
    private let step: Int

    init(step: Int, startsRunning: Bool) {
        self.step = step
        self.broadcaster = Broadcaster(TimerReading(isRunning: startsRunning))
    }

    var reading: TimerReading {
        broadcaster.value
    }

    func start() {
        modify { $0.isRunning = true }
    }

    func pause() {
        modify { $0.isRunning = false }
    }

    func reset() {
        modify { $0.elapsedSeconds = 0 }
    }

    func tick() {
        guard reading.isRunning else { return }

        modify { $0.elapsedSeconds += step }
    }

    func updates() -> AsyncStream<TimerReading> {
        broadcaster.subscribe()
    }

    func finish() {
        broadcaster.finish()
    }

    private func modify(_ change: (inout TimerReading) -> Void) {
        var reading = broadcaster.value
        change(&reading)
        broadcaster.send(reading)
    }
}

/// Screen of the Timer destination.
@MainActor
@Observable
public final class TimerScreenModel: DestinationScreen {
    public private(set) var reading = TimerReading()
    private let service: any TimerService

    init(service: any TimerService) {
        self.service = service
    }

    /// Follows the service until cancelled or the plugin is unloaded.
    public func observe() async {
        for await reading in await service.updates() {
            self.reading = reading
        }
    }

    /// Starts or pauses.
    public func toggle() async {
        if reading.isRunning {
            await service.pause()
        } else {
            await service.start()
        }
    }

    /// Back to zero.
    public func reset() async {
        await service.reset()
    }
}

/// A stopwatch whose ticking is owned by the plugin's scope: unloading it cancels the task.
public enum TimerFeature: FeaturePlugin {
    /// Typed settings of the feature.
    public struct Config: FeatureConfiguration {
        static let step = SettingField.stepper("step", title: "Seconds per tick", range: 1 ... 10, default: 1)
        static let autostart = SettingField.toggle("autostart", title: "Start automatically", default: false)
        public static var fields: [SettingField] {
            [step, autostart]
        }

        public var step: Int
        public var startsAutomatically: Bool

        public init(values: SettingsValues) {
            self.step = values[Self.step].intValue
            self.startsAutomatically = values[Self.autostart].boolValue
        }
    }

    public nonisolated static let descriptor = FeatureDescriptor(
        id: "timer",
        name: "Timer",
        summary: "A simple stopwatch",
        keywords: ["stopwatch", "clock", "chrono"],
        systemImage: "timer",
        order: 30,
        isEnabledByDefault: true
    )

    public static let inject = Inject(required: [
        NavigationKey.self, SettingsRegistryKey.self, ClockKey.self
    ])

    public static func apply(_ ctx: Context, config: Config) async throws {
        let service = DefaultTimerService(step: config.step, startsRunning: config.startsAutomatically)
        ctx.onDispose { service.finish() }
        try await ctx.every(.seconds(config.step), clock: ctx.require(ClockKey.self)) { service.tick() }
        try await ctx.provide(TimerServiceKey.self, service)
        try await ctx.installDestination(Destination(descriptor) { TimerScreenModel(service: service) })
        try await ctx.installSettings(SettingsSection(descriptor, fields: Config.fields))
    }
}
