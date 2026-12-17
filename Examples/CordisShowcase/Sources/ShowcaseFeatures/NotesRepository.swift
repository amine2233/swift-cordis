import Cordis
import Foundation

/// A user note.
public struct Note: Identifiable, Hashable, Codable, Sendable {
    public let id: UUID
    public let text: String
    public let createdAt: Date

    /// Creates a note.
    public init(id: UUID = UUID(), text: String, createdAt: Date = Date()) {
        self.id = id
        self.text = text
        self.createdAt = createdAt
    }
}

/// Persists notes, so they survive the Notes plugins being unloaded.
@CordisActor
public protocol NotesRepository: AnyObject, Sendable {
    /// Every saved note, oldest first.
    func loadNotes() -> [Note]
    /// Replaces the saved notes.
    func saveNotes(_ notes: [Note])
}

/// Note persistence.
public enum NotesRepositoryKey: ServiceKey { public typealias Value = any NotesRepository }

/// `NotesRepository` backed by `UserDefaults`.
@CordisActor
public final class UserDefaultsNotesRepository: NotesRepository {
    private let defaults: UserDefaults
    private let key = "showcase.notes"

    /// Creates a repository in the given suite, or in the standard one.
    public init(suiteName: String? = nil) {
        self.defaults = suiteName.flatMap(UserDefaults.init(suiteName:)) ?? .standard
    }

    public func loadNotes() -> [Note] {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode([Note].self, from: $0) } ?? []
    }

    public func saveNotes(_ notes: [Note]) {
        defaults.set(try? JSONEncoder().encode(notes), forKey: key)
    }
}

/// `NotesRepository` that lives only as long as the object: previews and tests.
@CordisActor
public final class InMemoryNotesRepository: NotesRepository {
    private var notes: [Note] = []

    /// Creates an empty repository.
    public init() {}

    public func loadNotes() -> [Note] {
        notes
    }

    public func saveNotes(_ notes: [Note]) {
        self.notes = notes
    }
}
