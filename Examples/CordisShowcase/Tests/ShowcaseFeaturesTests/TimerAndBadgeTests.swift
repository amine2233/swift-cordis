import Cordis
import CordisAppKit
import CordisTesting
import ShowcaseFeatures
import Testing

@Suite("Scoped effects: timer ticks and the notes badge")
@CordisActor
struct TimerAndBadgeTests {
    @Test("The timer ticks on ctx.every and stops with its plugin")
    func ticks() async throws {
        let clock = ManualClock()
        try await withShowcase(clock: clock) { app in
            let timer = try app.context.require(TimerServiceKey.self)
            #expect(await settle { clock.sleeperCount == 1 })
            timer.start()

            clock.advance(by: .seconds(1))
            #expect(await settle { timer.reading.elapsedSeconds == 1 })

            await app.manager.disable("timer")
            #expect(clock.sleeperCount == 0)
        }
    }

    @Test("The Notes destination is badged with the number of notes")
    func badge() async throws {
        try await withShowcase { app in
            let notes = try app.context.require(NotesServiceKey.self)
            let badge = { app.navigation.contributions.first { $0.item.id == "notes" }?.item.badge }

            notes.add("one")
            notes.add("two")
            #expect(await settle { badge() == 2 })

            for note in notes.notes {
                notes.delete(note.id)
            }
            #expect(await settle { badge() == nil })
        }
    }
}
