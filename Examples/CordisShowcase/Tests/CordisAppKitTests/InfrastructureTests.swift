import Cordis
import CordisAppKit
import Foundation
import Testing

@Suite("Registry, search and storage")
@CordisActor
struct InfrastructureTests {
    private func destination(_ id: FeatureID, order: Int) -> Destination {
        Destination(id: id, title: id.rawValue, systemImage: "doc", order: order) { BlankScreen() }
    }

    @Test("A batch publishes once, sorted by order")
    func batching() async {
        let registry = DefaultContributionRegistry<Destination>()
        let updates = registry.updates()

        registry.beginUpdates()
        _ = registry.register(destination("b", order: 2))
        _ = registry.register(destination("a", order: 1))
        registry.endUpdates()
        registry.finish()

        var published: [[FeatureID]] = []
        for await contributions in updates {
            published.append(contributions.map(\.item.id))
        }
        #expect(published == [[], ["a", "b"]])
    }

    @Test("Search matches every word, ignoring case and diacritics", arguments: [
        ("", ["page", "headless"] as [FeatureID]),
        ("RESUME", ["page"]),
        ("screen without", ["headless"]),
        ("zzz", [])
    ])
    func search(query: String, expected: [FeatureID]) {
        let descriptors = [PageFeature.descriptor, HeadlessFeature.descriptor]
        #expect(descriptors.matching(query).map(\.id) == expected)
    }

    @Test("UserDefaultsPluginStorage round-trips and removes values")
    func userDefaults() {
        let suite = "CordisAppKitTests.\(UUID().uuidString)"
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }
        let storage = UserDefaultsPluginStorage(suiteName: suite)
        #expect(storage.enabledFeatures() == nil)

        storage.setEnabledFeatures(["page"])
        storage.setValue(.int(3), forKey: "page.step")

        let reopened = UserDefaultsPluginStorage(suiteName: suite)
        #expect(reopened.enabledFeatures() == ["page"])
        #expect(reopened.value(forKey: "page.step") == .int(3))
        reopened.setValue(nil, forKey: "page.step")
        #expect(reopened.value(forKey: "page.step") == nil)
    }
}
