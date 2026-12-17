import Cordis
import CordisAppKit
import Foundation
import Observation

/// Notes, as other plugins see them.
@CordisActor
public protocol NotesService: AnyObject, Sendable {
    /// The notes in display order.
    var notes: [Note] { get }
    /// Saves a note; blank text is ignored.
    func add(_ text: String)
    /// Removes a note.
    func delete(_ id: Note.ID)
    /// The current notes followed by every later change.
    func updates() -> AsyncStream<[Note]>
}

/// The service `NotesStoreFeature` provides.
public enum NotesServiceKey: ServiceKey { public typealias Value = any NotesService }

@CordisActor
final class DefaultNotesService: NotesService {
    private let repository: any NotesRepository
    private let isNewestFirst: Bool
    private let broadcaster: Broadcaster<[Note]>

    init(repository: any NotesRepository, isNewestFirst: Bool) {
        self.repository = repository
        self.isNewestFirst = isNewestFirst
        let stored = repository.loadNotes()
        self.broadcaster = Broadcaster(isNewestFirst ? stored.reversed() : stored)
    }

    var notes: [Note] {
        broadcaster.value
    }

    func add(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        save(repository.loadNotes() + [Note(text: trimmed)])
    }

    func delete(_ id: Note.ID) {
        save(repository.loadNotes().filter { $0.id != id })
    }

    func updates() -> AsyncStream<[Note]> {
        broadcaster.subscribe()
    }

    func finish() {
        broadcaster.finish()
    }

    private func save(_ stored: [Note]) {
        repository.saveNotes(stored)
        broadcaster.send(isNewestFirst ? stored.reversed() : stored)
    }
}

/// Headless: provides `NotesService` and a settings section, and installs no destination.
public enum NotesStoreFeature: FeaturePlugin {
    /// Typed settings of the feature.
    public struct Config: FeatureConfiguration {
        static let newestFirst = SettingField.toggle("newestFirst", title: "Newest first", default: true)
        public static var fields: [SettingField] {
            [newestFirst]
        }

        public var isNewestFirst: Bool

        public init(values: SettingsValues) {
            self.isNewestFirst = values[Self.newestFirst].boolValue
        }
    }

    public nonisolated static let descriptor = FeatureDescriptor(
        id: "notes-store",
        name: "Notes Store",
        summary: "Keeps your notes; no screen of its own",
        keywords: ["memo", "storage", "headless"],
        systemImage: "internaldrive",
        order: 5,
        isEnabledByDefault: true
    )

    public static let inject = Inject(required: [SettingsRegistryKey.self, NotesRepositoryKey.self])

    public static func apply(_ ctx: Context, config: Config) async throws {
        let service = try DefaultNotesService(
            repository: ctx.require(NotesRepositoryKey.self),
            isNewestFirst: config.isNewestFirst
        )
        ctx.onDispose { service.finish() }
        try await ctx.provide(NotesServiceKey.self, service)
        try await ctx.installSettings(SettingsSection(descriptor, fields: Config.fields))
    }
}
