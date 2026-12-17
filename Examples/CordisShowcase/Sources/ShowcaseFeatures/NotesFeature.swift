import Cordis
import CordisAppKit
import Observation

/// Screen of the Notes destination.
@MainActor
@Observable
public final class NotesScreenModel: DestinationScreen {
    public private(set) var notes: [Note] = []
    public let showsDates: Bool
    private let service: any NotesService

    init(service: any NotesService, showsDates: Bool) {
        self.service = service
        self.showsDates = showsDates
    }

    /// Follows the service until cancelled or the Notes Store plugin is unloaded.
    public func observe() async {
        for await notes in await service.updates() {
            self.notes = notes
        }
    }

    /// Adds a note.
    public func add(_ text: String) async {
        await service.add(text)
    }

    /// Deletes a note.
    public func delete(_ id: Note.ID) async {
        await service.delete(id)
    }
}

/// The Notes destination, over the headless `NotesStoreFeature`.
public enum NotesFeature: FeaturePlugin {
    /// Typed settings of the feature.
    public struct Config: FeatureConfiguration {
        static let showDates = SettingField.toggle("showDates", title: "Show dates", default: false)
        public static var fields: [SettingField] {
            [showDates]
        }

        public var showsDates: Bool

        public init(values: SettingsValues) {
            self.showsDates = values[Self.showDates].boolValue
        }
    }

    public nonisolated static let descriptor = FeatureDescriptor(
        id: "notes",
        name: "Notes",
        summary: "Jot down short notes",
        keywords: ["memo", "text", "writing"],
        systemImage: "note.text",
        order: 10,
        requirements: [NotesStoreFeature.descriptor.id],
        isEnabledByDefault: true
    )

    public static let inject = Inject(required: [
        NavigationKey.self, SettingsRegistryKey.self, NotesServiceKey.self
    ])

    public static func apply(_ ctx: Context, config: Config) async throws {
        let service = try ctx.require(NotesServiceKey.self)
        let showsDates = config.showsDates
        let destination = try await ctx.installDestination(Destination(descriptor) {
            NotesScreenModel(service: service, showsDates: showsDates)
        })
        try await ctx.follow(service.updates()) { notes in destination.setBadge(notes.count) }
        try await ctx.installSettings(SettingsSection(descriptor, fields: Config.fields))
    }
}
