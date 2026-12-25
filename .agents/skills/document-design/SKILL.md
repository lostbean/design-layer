---
name: document-design
description: Creates or updates a high-level design layer from an existing repository so humans and code agents share the system's purpose, boundaries, abstractions, and important flows. Use when asked to document an architecture, explain a repository through a design layer, choose what belongs in design documentation, or reduce implementation detail in an existing layer. It documents the system and established intent; it does not redesign the system. Use design-document-syntax for exact Typst calls and mechanical contracts.
domains: [engineering]
status: ship
---

# Document design

## Contract

- Give humans and code agents the same architectural mental model: purpose, boundaries, principal concepts, and their cooperation. Code is authoritative for implemented detail; established owner intent supplies goals, constraints, principles, and rationale.
- Document the system faithfully. This skill does not choose its architecture, redesign its implementation, install workflows, or authorize broad document deletion. Separate implemented facts, accepted unbuilt intent, and unresolved inference; never infer a guarantee from a dependency or one passing test.
- Use the bundled [design-document-syntax](../design-document-syntax/SKILL.md) for file homes, Typst calls, vocabularies, and mechanical checks. Follow the host's pinned version; do not duplicate its contracts here.

## Workflow

```mermaid
flowchart TD
    A[Gather evidence and establish scope] --> B[Describe consumers, use cases, and system boundary]
    B --> C[Explain the current view using the checklist]
    C --> D{Does a consequential architectural question remain?}
    D -->|Yes, evidence is missing| E[Investigate or record uncertainty]
    E --> C
    D -->|Yes, internal cooperation needs explanation| F[Select a child view and name its question]
    F --> C
    D -->|No, or only implementation detail remains| G[Stop this branch and link to code]
    G --> H{Other selected views remain?}
    H -->|Yes| C
    H -->|No| I[Reconcile views and validate PDF and Markdown]
    I -->|Architectural explanation is incomplete| C
    I -->|Complete| J[Report sources, outputs, checks, and limits]
```

### 1. Gather evidence

Read repository instructions, existing documentation, public entry points, tests, and configuration. Trace a representative consumer use case through the implementation; investigate further only where a missing fact changes the explanation. Record supported claims, their evidence, and consequential uncertainties without creating a second implementation ledger.

Before minting an ADR number or a CONTEXT term, read `git worktree list` and the local branches for unmerged design-layer changes: new ADR numbers, new terms, or edits to the same sections. Reconcile with that line of work, or renumber, before writing; two branches that mint the same numbers or name one concept differently collide at merge.

Ask only for missing owner intent that materially changes the explanation; continue supported work meanwhile. When code contradicts accepted intent, describe the implemented state and preserve the discrepancy through the existing pending mechanism. Preserve decision history and do not invent rationale or ADRs.

### 2. Establish the baseline contract

Every part of the design is a `unit`, and every unit states the same contract. This baseline is the one shape every part has, at every depth. State each field from evidence. When the honest answer is none, say none with an empty list; never invent an answer to fill a field.

| Field        | State                                                                                  |
| ------------ | -------------------------------------------------------------------------------------- |
| Overview     | What the unit is and whose outcome it serves, in a few sentences.                      |
| Interface    | What the unit exposes to its callers: operations, commands, events, files.             |
| Invariants   | What always holds, whoever calls the unit and in whatever order.                       |
| Side effects | What the unit changes outside itself: storage, network, files, other units.            |
| Verification | The command or short statement by which the contract is checked.                       |
| Paths        | The directories that realize the unit. A unit that only groups other units lists none. |

Nest units to express the hierarchy; a parent unit states what its children share, and each child states its own contract. Give each unit a stable id and keep it when the unit is renamed or moved.

The root design document also carries the layer's foundation: at least one goal, one invariant, and one principle, established from evidence. It orients a reader before it decomposes the system: who uses the system, what they supply, what the system provides, and what is deliberately excluded. A context document carries none of this unless its aims differ from the root's.

Every other block is optional. Use one only when its rule holds:

| Block                    | Use it when                                                                | Never for                        |
| ------------------------ | -------------------------------------------------------------------------- | -------------------------------- |
| behavior                 | A person or caller acts on the unit and the outcome depends on conditions  | Internal modules                 |
| entity                   | The data's shape is a contract: persisted, or read by another unit         | Every table                      |
| workflow                 | A part decides commands one at a time, and its rules are the design        | A pipeline or a function library |
| bounded-context          | Several workflows share data, or send each other commands                  | Grouping source folders          |
| state-machine            | Three or more states and an illegal transition would be a bug              | A status flag                    |
| sequence                 | Three or more parties and the order or a failure between them is the point | A call chain inside one unit     |
| diagram                  | Relationships a list cannot hold; one question per diagram                 | Restating the folder tree        |
| pseudocode               | The branch order of a procedure is itself the design                       | Describing code that exists      |
| contract                 | Two independently owned units agree on something                           | A unit's own interface           |
| formula                  | A calculation is a domain rule                                             | Arithmetic                       |
| goal, no-goal, principle | The root, or a context whose aims differ from the root                     | Every document                   |
| ADR                      | Costly to reverse, surprising, a real trade-off                            | Routine choices                  |

A section, a subsection, and prose remain available for explanation that belongs to no single unit. Write a section or a subsection in the document body, never inside a unit: within a unit, a nested unit carries the structure. A fixed section order, a `System at a glance` section, and an `End-to-end walkthrough` section are conventions of the root document only.

### 3. Explain and selectively refine

Apply the checklist to the whole system, then repeat it for each selected domain, responsibility, or abstraction. At a child view, the outside world includes its siblings and parent. Consider every question, but document only relevant answers; explain an important absence, such as no durable state, instead of filling empty template sections.

| Question                   | Capture at this view                                                                                                                                               |
| -------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Purpose and boundary       | Whose outcome does this part serve? What enters, leaves, or stays outside? What does it own or depend on?                                                          |
| Concepts and data          | What are the principal concepts, relationships, and validity rules? What is authoritative, derived, or transient? Where is incoming data interpreted or validated? |
| State and evolution        | Who owns state? How can it change, and who decides legal transitions? Is the relevant model a state machine, reducer/store, workflow, or another abstraction?      |
| Persistence and durability | What survives restart, where, and under whose authority? Which transaction, consistency, concurrency, retention, or recovery boundaries shape the guarantees?      |
| Actions and control        | What triggers work: a user action, call, event, schedule, or job? Who decides, coordinates, and performs effects? What is synchronous or asynchronous?             |
| Flow and cooperation       | How do the abstractions combine to deliver a representative outcome? Trace important data, control, and state changes across boundaries.                           |
| Failure and constraints    | What happens on refusal, partial failure, duplication, or interruption? Which trust, ordering, retry, idempotency, or operational assumptions affect the model?    |
| Rationale and navigation   | Which supported trade-offs or principles explain this structure? What remains uncertain, and where should a reader investigate in code?                            |

Describe the actual modeling approach and its consequences, not just its technology name. For example, explain which actions enter a Redux-style store, how reducers evolve state, and where effects happen; naming Redux alone does not explain the model. For durable background work, explain what is persisted, what triggers execution, and which retry or recovery assumptions matter.

**Refine only for a named architectural question.** First describe sibling responsibilities at a consistent level and their cooperation. Select a deeper view when hiding its internal abstractions would obscure ownership, a guarantee, a significant lifecycle, or how the outcome is produced. Repeat the checklist there, then reconcile the result with its parent and siblings; do not descend through every branch automatically.

**Stop when the reader can explain the role, concepts, interactions, state ownership, and important constraints, and knows where to investigate further.** Do not require reconstruction from documentation alone. Functions, classes, fields, endpoint catalogues, retry constants, and full schemas normally belong in code or reference documentation; include one only when it changes the architectural explanation. An interface, state, or directory does not by itself justify another view.

Domains, deployment units, storage boundaries, and source modules are different relationships. Do not force them into one hierarchy or invent domains, aggregates, state machines, or databases to match available widgets. Give shared concepts one canonical home and link to them rather than duplicating their explanation. Recursion need not create another file: a deeper view is a nested unit, and it states the same contract as its parent.

Adapt the questions to the system: libraries emphasize host responsibilities, resource lifetimes, extension points, side effects, and compatibility; frontends emphasize user journeys, local/server state, rendering, accessibility, offline behavior, and synchronization; backends emphasize callers, authorization, transactions, and asynchronous work. Pipelines emphasize stage inputs, outputs, side effects, reproducibility, and restart behavior. These are lenses, not mandatory architectures.

### 4. Represent and reconcile

A unit's contract answers most questions. Add a block from the table in step 2 only when its rule holds, and choose the smallest representation that answers the question:

| Meaning                                       | Carrier                                                                          |
| --------------------------------------------- | -------------------------------------------------------------------------------- |
| Purpose, rationale, limits                    | Short prose and applicable foundation blocks                                     |
| Boundaries, responsibilities, relationships   | `diagram`; `components` or a table for a short inventory                         |
| Domain model                                  | Prose, table, or semantic diagram; `entity` only when its structured fields help |
| Commands, the rules that decide them, effects | `workflow`; name guards in words, never payload fields                           |
| State evolution                               | `state-machine`, with abstraction limits explained                               |
| Cooperation over time                         | `sequence` or a short walkthrough                                                |
| Comparisons                                   | Table; chart only for meaningful quantitative evidence                           |
| Otherwise inexpressible drawing               | `figure-block` with a raw `typst` body                                           |

Prefer semantic widgets and solved layout; use `diagram-native` when deliberate positioning conveys meaning. Give each drawing one question, labeled relationships, and a clear scope. Keep ownership, deployment, and temporal views separate when combining them obscures meaning; labels must carry meaning without color. Explain delivery and failure assumptions in adjacent prose.

Raw Typst figures become drawings in PDF and fenced source in Markdown; captions or prose must explain their architectural meaning. Evaluated figure bodies and embedded SVGs remain unsupported by the Markdown projector. Inspect actual projection rather than assuming visual claims survive. New widgets require explicit scope, recurring need, defined semantics, Markdown representation, validation, and gallery coverage.

Walk a representative use case across the completed views. Resolve inconsistent names, boundaries, owners, and guarantees; add failure or recovery paths where they change the architectural understanding. Preserve unique rationale and incoming references when consolidating material. Update generated artifacts through their owner.

### 5. Validate and maintain

- Confirm every unit states its five sections and its paths in both PDF and Markdown, and that each optional block meets its rule in step 2. A newcomer should be able to connect consumer outcomes to the units that produce them, including significant state and failure boundaries.
- After changing a unit, regenerate the folder contracts with the pinned tools and commit them with the design change. A listed directory's `AGENTS.md` carries the unit's contract; the gate fails when it is stale.
- Check claims against evidence and label remaining uncertainty. Review each deeper view's named question and stopping point; remove duplicate or implementation-level detail without losing consequential meaning.
- Render with the pinned tools and run the declared gate. Read the Markdown projection for the claims, directions, boundaries, and transitions you changed. The PDF is generated from the same sources for a person to read: look at a rendered page only when the user reports how it looks. Use manifests and exact sections for large projections.
- During a run of many small accepted deltas, save the sources after each delta and render and gate at checkpoints: after a coherent group of deltas and before reporting. A host whose pre-commit hook requires a fresh rendered artifact needs a render before each commit.
- After resolving a merge conflict in `design.typ` or `CONTEXT.typ`, re-check bracket balance and entry separators around every resolved hunk, and compare term and statement counts with both sides. Cutting text at conflict markers can drop a `]` or a `),` `(`, and not every such slip fails the gate.
- Report authored sources, rendered outputs, checks performed, and limitations. An unavailable check is not a pass; well-formed documentation neither accepts the architecture nor proves the code implements its claims.
- On later changes, revisit affected views and their parent interactions when purpose, ownership, abstractions, constraints, or important cooperation changes. Ordinary refactoring should usually leave the layer unchanged. Keep current architecture, proposals, and history distinct through existing artifacts.

## Show design changes

When a reader asks what changed between revisions, run the host's forwarded
review app with the baseline revision and a fresh temporary PDF path. Share
the PDF and keep it out of commits. The PDF is generated from the sources for
a person to read; an agent has no reason to open or check it.

For a pull request, compare the head with its merge base and link the artifact
from the CI check. Before summarizing changes for the user, read the same
comparison as JSON, and name the native drawings and formulas it marks as
needing review. See
[design-document-syntax](../design-document-syntax/SKILL.md#reviewing-changes-between-revisions)
for commands and CI setup.
