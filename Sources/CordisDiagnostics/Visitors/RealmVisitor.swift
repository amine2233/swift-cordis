import CordisKernel

/// Reports missing services that exist, or are declared, in another realm.
struct RealmVisitor: DiagnosticVisitor {
    private var plugins: [PluginInfo] = []
    private var slots: [SlotInfo] = []
    private var missing: [DependencyInfo] = []

    init() {}

    mutating func visit(_ plugin: PluginInfo) {
        plugins.append(plugin)
    }

    mutating func visit(_ slot: SlotInfo) {
        slots.append(slot)
    }

    mutating func visit(_ dependency: DependencyInfo) {
        if !dependency.isAvailable { missing.append(dependency) }
    }

    func makeDiagnostics() -> [Diagnostic] {
        let claims = SlotClaim.all(plugins: plugins, slots: slots)
        return missing.compactMap { dependency in
            let elsewhere = claims.filter {
                $0.slot.service == dependency.slot.service && $0.slot.realm != dependency.slot.realm
            }
            return elsewhere.isEmpty ? nil : mismatch(dependency, foundIn: elsewhere)
        }
    }

    private func mismatch(_ dependency: DependencyInfo, foundIn claims: [SlotClaim]) -> Diagnostic {
        let name = plugins.name(of: dependency.plugin)
        let found = claims.map(\.slot.realm).uniqued().map { realm in
            let claimants = claims.filter { $0.slot.realm == realm }.map { plugins.name(of: $0.plugin) }
            return "realm \(realm) (\(claimants.joined(separator: ", ")))"
        }
        return Diagnostic(
            severity: dependency.isRequired ? .error : .warning,
            code: .realmMismatch,
            message: "\(name) expects \(dependency.slot.service) in realm \(dependency.slot.realm), "
                + "but it was found in \(found.joined(separator: ", "))",
            plugins: ([dependency.plugin] + claims.compactMap(\.plugin)).uniqued()
        )
    }
}
