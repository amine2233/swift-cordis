import Cordis
import CordisAppKit
import Observation

/// Figures computed from the notes.
public struct NoteStatistics: Hashable, Sendable {
    public let noteCount: Int
    public let wordCount: Int
    public let longestNoteLength: Int

    /// Computes the figures of `notes`.
    public init(_ notes: [Note]) {
        self.noteCount = notes.count
        self.wordCount = notes.reduce(0) { $0 + $1.text.split(whereSeparator: \.isWhitespace).count }
        self.longestNoteLength = notes.map(\.text.count).max() ?? 0
    }
}

/// Screen of the Stats destination.
@MainActor
@Observable
public final class StatsScreenModel: DestinationScreen {
    public private(set) var statistics = NoteStatistics([])
    public let showsWordCount: Bool
    private let notes: any NotesService

    init(notes: any NotesService, showsWordCount: Bool) {
        self.notes = notes
        self.showsWordCount = showsWordCount
    }

    /// Follows the notes until cancelled or the Notes Store plugin is unloaded.
    public func observe() async {
        for await notes in await notes.updates() {
            statistics = NoteStatistics(notes)
        }
    }
}

/// Depends on `NotesService`: unload the Notes Store and this plugin goes pending, taking its destination
/// with it.
public enum StatsFeature: FeaturePlugin {
    /// Typed settings of the feature.
    public struct Config: FeatureConfiguration {
        static let wordCount = SettingField.toggle("wordCount", title: "Count words", default: true)
        public static var fields: [SettingField] {
            [wordCount]
        }

        public var showsWordCount: Bool

        public init(values: SettingsValues) {
            self.showsWordCount = values[Self.wordCount].boolValue
        }
    }

    public nonisolated static let descriptor = FeatureDescriptor(
        id: "stats",
        name: "Stats",
        summary: "Figures about your notes",
        keywords: ["statistics", "count", "chart"],
        systemImage: "chart.bar",
        order: 40,
        requirements: [NotesStoreFeature.descriptor.id]
    )

    public static let inject = Inject(required: [
        NavigationKey.self, SettingsRegistryKey.self, NotesServiceKey.self
    ])

    public static func apply(_ ctx: Context, config: Config) async throws {
        let notes = try ctx.require(NotesServiceKey.self)
        let showsWordCount = config.showsWordCount
        try await ctx.installDestination(Destination(descriptor) {
            StatsScreenModel(notes: notes, showsWordCount: showsWordCount)
        })
        try await ctx.installSettings(SettingsSection(descriptor, fields: Config.fields))
    }
}
