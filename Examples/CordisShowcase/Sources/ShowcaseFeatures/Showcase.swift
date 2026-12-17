import Cordis
import CordisAppKit

/// The manifest of the sample app. It is the only place that names the features.
public enum Showcase {
    /// The sample features, preceded by the adapters they need.
    public static func plugins(
        notes: any NotesRepository,
        forecasts: any ForecastProviding = FakeForecastProvider(),
        clock: any Clock<Duration> = ContinuousClock()
    ) -> [BundledPlugin] {
        [
            BundledPlugin { context in
                try await context.provide(NotesRepositoryKey.self, notes)
                try await context.provide(ForecastProviderKey.self, forecasts)
                try await context.provide(ClockKey.self, clock)
            },
            .feature(NotesStoreFeature.self),
            .feature(NotesFeature.self),
            .feature(WeatherFeature.self),
            .feature(TimerFeature.self),
            .feature(StatsFeature.self),
            .feature(InspectorFeature.self)
        ]
    }

    /// Launches the sample app, persisting into the given `UserDefaults` suite.
    public static func launch(
        platform: HostPlatform,
        suiteName: String? = "CordisShowcase"
    ) async throws -> PluggableApp {
        let storage = await UserDefaultsPluginStorage(suiteName: suiteName)
        let notes = await UserDefaultsNotesRepository(suiteName: suiteName)
        return try await PluggableApp.launch(
            storage: storage,
            platform: platform,
            plugins: plugins(notes: notes)
        )
    }
}
