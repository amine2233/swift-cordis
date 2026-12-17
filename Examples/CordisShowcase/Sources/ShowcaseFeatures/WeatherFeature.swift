import Cordis
import CordisAppKit
import Foundation

/// One day of forecast.
public struct Forecast: Identifiable, Hashable, Sendable {
    public let day: Int
    public let celsius: Int
    public let condition: String

    public var id: Int {
        day
    }
}

/// Supplies forecasts.
public protocol ForecastProviding: Sendable {
    /// The coming days for `city`.
    func forecast(for city: String) -> [Forecast]
}

/// Made-up, but stable for a given city, forecasts.
public struct FakeForecastProvider: ForecastProviding {
    /// Creates the fake provider.
    public init() {}

    public func forecast(for city: String) -> [Forecast] {
        let conditions = ["Sunny", "Cloudy", "Rainy", "Windy"]
        let seed = city.lowercased().unicodeScalars.reduce(0) { ($0 &+ Int($1.value)) % 1_009 }
        return (0 ..< 5).map { day in
            Forecast(day: day, celsius: (seed + day * 7) % 30, condition: conditions[(seed + day) % 4])
        }
    }
}

/// The forecast source used by `WeatherFeature`.
public enum ForecastProviderKey: ServiceKey { public typealias Value = any ForecastProviding }

/// Why the weather plugin refused a configuration or failed to start.
public enum WeatherError: Error, Equatable, CustomStringConvertible {
    case emptyCity
    case simulatedOutage

    public var description: String {
        switch self {
        case .emptyCity: "City must not be empty"
        case .simulatedOutage: "Simulated outage: the weather service is unreachable"
        }
    }
}

/// Screen of the Weather destination. A new configuration restarts the plugin, which builds a new screen.
@MainActor
public final class WeatherScreenModel: DestinationScreen {
    public let city: String
    public let unitSymbol: String
    private let isFahrenheit: Bool
    public let forecasts: [Forecast]

    init(city: String, isFahrenheit: Bool, forecasts: [Forecast]) {
        self.city = city
        self.isFahrenheit = isFahrenheit
        self.unitSymbol = isFahrenheit ? "°F" : "°C"
        self.forecasts = forecasts
    }

    /// The temperature of `forecast` in the configured unit.
    public func temperature(of forecast: Forecast) -> Int {
        isFahrenheit ? forecast.celsius * 9 / 5 + 32 : forecast.celsius
    }
}

/// Shows a fake forecast. Demonstrates `validate` (empty city) and a failing `apply` (outage).
public enum WeatherFeature: FeaturePlugin {
    /// Typed settings of the feature.
    public struct Config: FeatureConfiguration {
        static let city = SettingField.text("city", title: "City", default: "Paris")
        static let unit = SettingField.choice(
            "unit",
            title: "Unit",
            options: ["Celsius", "Fahrenheit"],
            default: "Celsius"
        )
        static let outage = SettingField.toggle("outage", title: "Simulate outage", default: false)
        public static var fields: [SettingField] {
            [city, unit, outage]
        }

        public var city: String
        public var isFahrenheit: Bool
        public var simulatesOutage: Bool

        public init(values: SettingsValues) {
            self.city = values[Self.city].stringValue
            self.isFahrenheit = values[Self.unit].stringValue == "Fahrenheit"
            self.simulatesOutage = values[Self.outage].boolValue
        }
    }

    public nonisolated static let descriptor = FeatureDescriptor(
        id: "weather",
        name: "Weather",
        summary: "A five-day forecast (fake data)",
        keywords: ["forecast", "météo", "temperature", "rain"],
        systemImage: "cloud.sun",
        order: 20
    )

    public static let inject = Inject(required: [
        NavigationKey.self, SettingsRegistryKey.self, ForecastProviderKey.self
    ])

    public static func validate(config: Config) throws {
        if config.city.trimmingCharacters(in: .whitespaces).isEmpty { throw WeatherError.emptyCity }
    }

    public static func apply(_ ctx: Context, config: Config) async throws {
        if config.simulatesOutage { throw WeatherError.simulatedOutage }

        let forecasts = try ctx.require(ForecastProviderKey.self).forecast(for: config.city)
        try await ctx.installDestination(Destination(descriptor) {
            WeatherScreenModel(city: config.city, isFahrenheit: config.isFahrenheit, forecasts: forecasts)
        })
        try await ctx.installSettings(SettingsSection(descriptor, fields: Config.fields))
    }
}
