import CordisKernel

/// Reports missing services and slots claimed by several providers.
struct DependencyVisitor: DiagnosticVisitor {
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
        missing.map(missingService) + providerConflicts()
    }

    private func missingService(_ dependency: DependencyInfo) -> Diagnostic {
        let name = plugins.name(of: dependency.plugin)
        let verb = dependency.isRequired ? "requires" : "optionally uses"
        return Diagnostic(
            severity: dependency.isRequired ? .error : .warning,
            code: dependency.isRequired ? .missingRequiredService : .missingOptionalService,
            message: "\(name) \(verb) \(dependency.slot.label), which is not available",
            plugins: [dependency.plugin]
        )
    }

    private func providerConflicts() -> [Diagnostic] {
        let claims = SlotClaim.all(plugins: plugins, slots: slots)
        let claimsBySlot = Dictionary(grouping: claims, by: \.slot)
        return claims.map(\.slot).uniqued().compactMap { slot in
            guard let claimants = claimsBySlot[slot], claimants.count > 1 else { return nil }

            let names = claimants.map { plugins.name(of: $0.plugin) }.joined(separator: ", ")
            return Diagnostic(
                severity: .error,
                code: .providerConflict,
                message: "\(slot.label) has more than one provider: \(names)",
                plugins: claimants.compactMap(\.plugin)
            )
        }
    }
}
