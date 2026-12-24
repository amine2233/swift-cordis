---
id: "0014"
title: "CordisDiagnostics dependency diagnostics"
type: mini
status: in-review            # draft | in-review | accepted | rejected | implemented | superseded | abandoned
authors: ["Amine BENSALAH <amine.bensalah@intech-consulting.fr>"]
reviewers: []
decider: "Amine BENSALAH"
created: 2026-12-24
review-deadline: ""
discussion: "https://github.com/amine2233/swift-cordis/issues/19"
supersedes: ""           # "<id> §x.y" when replacing (part of) another proposal
amends: "0004"           # proposal this one extends without contradicting
amended-by: ""
superseded-by: ""
---

# Proposal 0014 — CordisDiagnostics dependency diagnostics

> Format: mini (new public product, first external dependency).
> The key words MUST, MUST NOT, SHOULD, SHOULD NOT and MAY are to be interpreted as described in RFC 2119.

## Summary

We propose an opt-in `CordisDiagnostics` library product, depending on `CordisKernel` and SwiftGraph, whose `app.diagnose().print()` explains missing services, dependency cycles, realm mismatches, provider conflicts and stuck plugins. It reads one `RuntimeSnapshot`, which gains dependency and declaration data, at the cost of a first external dependency confined to that product.

## Context and problem

A plugin whose required service is absent stays `.pending` silently. `RuntimeSnapshot` (Proposal 0004) shows the status but not what the plugin waits for. Two plugins that require each other's service are the worst case: both stay pending, neither ever calls `provide`, so no runtime data links them and `RestartLoopDetected` never fires. Slots also carry only the printed service name, and two different keys can print the same name.

## Goals and non-goals

**Goals**

- **G1** — Report missing required and optional services, provider conflicts, realm mismatches, and pending, failed or halted plugins, each with the reason.
- **G2** — Find cycles between plugins that are still pending.
- **G3** — Return typed diagnostics usable in assertions (`report.errors.isEmpty`).
- **G4** — Leave reactive behaviour unchanged and keep SwiftGraph out of every other product.

**Non-goals**

- **NG1** — Running diagnostics automatically, or replacing `RestartLoopDetected`.
- **NG2** — Publishing or validating services from `provides`.
- **NG3** — Mermaid and JSON output, deferred to a follow-up behind the same `DiagnosticFormatter` protocol.

## Proposal

```swift
import CordisDiagnostics

app.diagnose().print()
app.diagnose(.cycles).print()     // or .dependencies, .realms, .status
#expect(app.diagnose().errors.isEmpty)
```

Kernel additions, all source-compatible:

- `Plugin.provides: [ServiceID]`, empty by default and derived from `Key` by `ServicePlugin`. It is metadata: it publishes nothing and reactive code MUST NOT read it.
- `RuntimeSnapshot.dependencies: [DependencyInfo]`, `PluginInfo.provides`, `PluginInfo.isHalted` and `SlotInfo.slot`, under the provisional record shape of Proposal 0004.

`CordisDiagnostics` runs one internal visitor per concern over the snapshot through the public `RuntimeVisitor` protocol. Two graphs are kept separate, with edges from consumer to provider: the **declared** graph (`inject` against `provides`, whatever the status) and the **runtime** graph (current providers). Services are compared by `Slot`, never by name. A cycle made only of required injections is an error; one through an optional injection is a warning, because it may never loop.

SwiftGraph types MUST NOT appear in the public API. Vertices are integer indices, since `PluginID` is not `Codable` and plugin names are not unique. Cycles are enumerated only for `.cycles` and `.all`, and only after a topological sort shows that the graph is cyclic.

## Alternatives considered

| Option | For | Against | Verdict |
| --- | --- | --- | --- |
| Do nothing | no new API | pending plugins stay unexplained | Rejected |
| Runtime graph only | no `provides` needed | cannot see a cycle between pending plugins | Rejected |
| Diagnostics inside `CordisKernel` | one import | forces SwiftGraph on every consumer | Rejected |
| Hand-written cycle search | no dependency | graph algorithms to own and test | Rejected |
| Separate opt-in product with SwiftGraph | confined dependency, kernel stays small | one more product to keep stable | Proposed |

## Risks

Undeclared services: a pending plugin that does not declare `provides` cannot appear as a provider in a declared cycle; the README says so. Cost: enumerating cycles is exponential in the worst case, hence the check first and the targeted scopes. Naming: two instances of one plugin type print the same name; `Diagnostic.plugins` tells them apart. Dependency: SwiftGraph is pinned in `Package.resolved`. Rollback: delete the product; the snapshot fields can stay unused.

## Open questions

1. Should an active plugin that did not publish a service it declares be reported? (proposed: not in this version)

## Review log

| Date | Reviewer | Verdict | Changes made |
| --- | --- | --- | --- |

## Decision

## Amendments

<!-- Append-only after acceptance. -->
