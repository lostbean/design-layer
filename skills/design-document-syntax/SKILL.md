---
name: design-document-syntax
description: The format specification for a design layer — the Typst that `design.typ` and `CONTEXT.typ` are authored in, the markdown that `docs/adr/` and `COVERAGE.md` stay in, and the contracts the renderer and the gate decide pass or fail on. Covers the artifact set and where each file lives, the bindings a design document exports, the `terms` array a glossary exports, ADR anchors, the block functions and their required arguments, the `unit` block and its code paths, the generated folder contracts, the section spine, the pending ledger, the behavior clause calls and `level`, the entity census, the context selectors, and how the renderer is pinned. Use when writing or editing a `design.typ`, a `CONTEXT.typ`, or an ADR; when a compile or gate run reports a violation and the correct call is needed; when asking "what function do I call for this?", "how do I write a unit / an invariant / a behavior rule / an entity", "where does this file go", "why is this AGENTS.md stale", "why did my foundation fail to compile"; or when bootstrapping a design layer in a repo that has none.
domains: [engineering]
status: ship
---

# Design document syntax

A design layer is authored Typst. `design.typ` and `CONTEXT.typ` are Typst
modules that call a projected library; the files under `docs/adr/`, plus
`CONTEXT-MAP.md` and `COVERAGE.md`, are plain markdown holding declared
anchors. A renderer compiles the layer into one PDF, and a gate decides whether
the layer is well-formed.

This document is the format specification: what you may write, where it goes,
and which rules a machine actually decides. It does not say when a system is
worth designing or whether its architecture is good. Use
[document-design](../document-design/SKILL.md) for documentation scope, depth,
and representation choices; this specification owns their exact notation.

## How to read this document

The block vocabulary has one live demonstration: `fixtures/gallery.typ`
in the design-layer repository. Every function the library projects for an
author appears there once, written in real syntax, and a self-test fails if a
projected function is missing from it or stops rendering. **Read the gallery
for syntax; read the tables below as an index into it.** A table here tells you
which function to reach for and what its contract requires. The gallery shows
you the function working.

Three words are used precisely throughout:

- **Machine-checked** — the renderer or a gate script decides pass or fail on
  this, fail-closed. Break it and you get a violation naming the file and the
  line. This severity is reserved for what makes the OUTPUT wrong: a value
  outside a declared vocabulary, a citation or diagram edge that resolves to
  nothing, a malformed date or altitude, a `unit` missing a required field or
  carrying a duplicate id or an illegal path. The renderer would have to invent
  a meaning to continue, and a design document must never guess.
- **Guideline** — the renderer holds the rule, REPORTS it on every render, and
  renders anyway. The report names the rule, the offending item, and what was
  expected; the run ends with a count summary; the exit code does not change.
  This is the severity of every STRUCTURAL opinion — which foundation kinds
  the root document declares and in what order, whether a required argument of
  an optional block was filled, the shape of a clause or a cardinality —
  because a design legitimately
  changes shape and a layer missing one level may be missing it for a good
  reason. `DESIGN_STRICT=1`, or the `lint` sweep (§6), promotes every guideline
  to a hard error for a repo that wants the stricter ratchet.
- **Convention** — no check enforces it at all. It is stated because a layer
  that ignores it reads badly, but nothing will stop you.

The split matters when reading the rest of this document: "required" almost
always means **guideline-required** — the renderer expects it and says so, and
your document still renders without it. The one block whose required arguments
are machine-checked is `#unit` (§5), with `#workflow` and `#bounded-context`, which are units.

Every command below is a `nix run` against the design-layer flake. A host repo
copies nothing in: the scripts, the schema, and the renderer travel together as
one pinned bundle, and the host stores only its own sources.

The shared `render`, `check`, `context`, and `units` apps prepare the layer-local `.render`
library from their selected bundle. Forward those apps directly in consumer Nix
configuration; do not copy a projection wrapper into each repository. `check`
also prepares layers supplied through its validated `--nested-project` arguments.
Generated library refresh does not update a stale rendered PDF.

### Optional README excerpts from tested examples

When a host wants README code to follow its tested example projects, forward
`design-layer.apps.${system}.snips` as `apps.snips` in its per-system flake outputs.
Use the existing `github:lostbean/design-layer/main` input and commit its lockfile;
do not copy a parser or checker into the host.

Mark a source region with `// snips-start: example` and `// snips-end: example`
(using the source language's comment syntax). Place
`<!-- snips: examples/basic/src/main.gleam#example -->` immediately before its
README code fence. Paths are relative to that README. With Prettier, wrap the
marker and fence in its standard `prettier-ignore-start` / `prettier-ignore-end`
range, with blank lines inside the range boundaries; Snips requires adjacency
between its marker and the fence.

Format and test the source example, then synchronize with
`nix run .#snips -- --commands deny README.md`. In CI, run
`nix run --no-update-lock-file .#snips -- --check --commands deny README.md`,
listing nested READMEs explicitly as additional arguments. Keep the examples in
the normal compilation and behavioral test gate. Snips verifies excerpt freshness
only; it is independent of the Typst design check and does not establish example
correctness. Use the shared app directly, without a local checker script.

---

## 1 · The artifact set and where it lives

The design layer is **three artifacts owning three concerns**, joined by
cross-references.

| Artifact                            | Owns                                                                 | Never contains                                                   |
| ----------------------------------- | -------------------------------------------------------------------- | ---------------------------------------------------------------- |
| `design.typ` → a chapter of the PDF | the design itself — the current, actual snapshot, presented visually | a restated definition; a re-argued decision — cite the other two |
| `CONTEXT.typ`                       | semantics — the canonical definition, one term per slug              | implementation detail                                            |
| `docs/adr/NNNN-slug.md`             | rationale — the canonical argument, one decision per anchor          | a duplicate of either of the above                               |

The design document is not a link farm. It presents structure, narrative, and
visuals in full, and points out only where a word needs knowing or a reader
would genuinely ask "why?". Definitions and rationale have canonical homes
elsewhere; the design document states what the design **is**.

### The ADRs stay markdown

Authoring in `design.md` + `CONTEXT.md` was removed; the Typst modules are the
only authoring surface for the design and its glossary. The ADRs did not move
with them, and neither did `CONTEXT-MAP.md` or `COVERAGE.md`. They were never
the authoring surface — they are indexes and records a reader browses in a
forge — so they stay plain markdown with the anchor contract of §2.

A layer still carrying a `design.md` is **refused by name**: the aggregate and
the integrity check both name every leftover markdown source and point at the
migration, rather than walking past it. Walking past it would report "no design
layer" against a directory visibly full of design documents, and send the
reader after the wrong fault.

A dangling design-ish reference is **machine-checked**: the gate's integrity
check resolves every one and reports the ones that do not land.

### Single-context layout — the default

```
docs/design/design.typ         # the design source (authored)
docs/design/CONTEXT.typ        # the glossary — declares the term slugs
docs/design/design-layer.pdf   # generated — the ONE rendered document
docs/COVERAGE.md               # the coverage map (optional)
docs/adr/0001-slug.md          # append-only decision records
```

### Multi-context layout

```
docs/CONTEXT-MAP.md                # entry: links each context's CONTEXT.typ
docs/design/design.typ             # the root design source
docs/design/design-layer.pdf       # generated — ONE document, the whole layer
docs/design/<context>/design.typ   # a context's design source
docs/design/<context>/CONTEXT.typ  # that context's glossary
docs/COVERAGE.md
docs/adr/NNNN-slug.md              # central — rationale often spans contexts
```

`<context>` is exactly **one** path segment in kebab-case, matching
`^[a-z0-9][a-z0-9-]*$`. A context folder holds only that context's layer files.

Split into contexts when a **second real vocabulary** appears — not on module
count. Four design documents for a five-module project is the smell. Each
context earns its place by carrying real vocabulary of its own. A domain may
organize several contexts, but ownership follows the local domain vocabulary,
not a privileged path.

### The layer is homed, never colocated

Every layer artifact lives under `docs/` at its declared home. The design
references the system by path; the system's source directories never host layer
files. A source directory may carry a **folder contract** — a generated region
of its `AGENTS.md` — which is output derived from a `unit`, not a layer file
(§5). A context is a unit of the design, not of the source tree, so its folder
is `docs/design/<context>/` even when the context happens to match one source
directory exactly.

**Machine-checked.** The declared homes are:

| Basename           | Home                                                             |
| ------------------ | ---------------------------------------------------------------- |
| `CONTEXT-MAP.md`   | `docs/CONTEXT-MAP.md`                                            |
| `COVERAGE.md`      | `docs/COVERAGE.md`                                               |
| `design.typ`       | `docs/design/design.typ` or `docs/design/<context>/design.typ`   |
| `CONTEXT.typ`      | `docs/design/CONTEXT.typ` or `docs/design/<context>/CONTEXT.typ` |
| `design-layer.pdf` | `docs/design/design-layer.pdf`                                   |

A file carrying one of those basenames found anywhere else is a mishomed stray
and fails the gate.

Two consequences follow, both machine-checked:

- **The layer renders as ONE document.** `docs/design/design-layer.pdf` is the
  whole layer; a context renders as a chapter of it and emits no sibling PDF.
  A per-context `design.pdf` is a stray left by an older render.
- **In multi-context mode there is no root glossary.** Every glossary lives in
  its context folder. A `docs/design/CONTEXT.typ` alongside context folders is
  an orphan.

### `COVERAGE.md`

`docs/COVERAGE.md` is the coverage map: a table with one row per meaningful
system part, each row carrying a status that says whether the design covers it.
Its **name, its home, and the integrity of its links** are machine-checked like
any other layer artifact — a row pointing at a design section that does not
exist fails the gate.

The same breadth axis can also be carried **inside** a design document, as a
`#coverage(…)` call (§3). There the statuses are machine-checked by the
renderer: a row must be `captured`, `standard`, or `out-of-scope`, and a row
that is not `captured` must state a reason, so an absence is a recorded
decision rather than an oversight.

What earns a part one status rather than another is a judgment call this
specification does not make. The file is optional; a layer without one is
well-formed.

### Host `README.md` and `AGENTS.md` files

A host may keep a `README.md` and an `AGENTS.md` beside its code that point
into the layer. The gate reads every such file outside `docs/` — enumerated
with `git ls-files` in a git repo, so ignored and vendored trees never enter,
and with symlinks skipped, so a `CLAUDE.md` linked to `AGENTS.md` is read
once. Only links that resolve under `docs/design/` or `docs/adr/` are
checked; a link anywhere else is the host's business. Each violation names
the file and line.

- A link into a design source with a fragment,
  `docs/design/design.typ#<slug>` or `docs/design/<context>/design.typ#<slug>`,
  must name a section's rendered id, by the same slug rule as any section link,
  or a unit's anchor `unit-<id>`. A generated folder contract carries one such
  link per unit it names and is checked like any other `AGENTS.md`: a link to
  an id no unit declares is reported at the file and line.
- A link into `docs/adr/` must open an existing ADR. A link to an ADR that a
  successor supersedes is reported as an **advisory** naming the successor;
  the exit code is untouched.
- Any other link into `docs/design/` or `docs/adr/` must open an existing file.
- Under a level-two heading `## Designed, not built`, every top-level list
  item begins with the exact title of a pending entry in bold, and that title
  must equal the `title:` of a `pending-entry` in some design document:

  ```md
  ## Designed, not built

  - **Release withdraws a confirmed booking** — the transition has no caller.
  ```

  An item without the bold title fails as unreadable. A README without that
  heading is not read for titles.

### The context map declares relationships

`docs/CONTEXT-MAP.md` is more than a link index. Each context entry carries a
one-line description of what that context owns, and a relationships section
declares every cross-context relationship in the DDD vocabulary, with its
direction:

`customer/supplier` · `conformist` · `anti-corruption layer` · `shared kernel` ·
`separate ways`

A term shared across contexts names exactly one **owning** context. Every other
context cites the owner's slug and never redefines it. The map owns
context-level relationships only — fine-grained structural relations, module
seams, and flows live in the root design document's system-at-a-glance section.

---

## 2 · Declarations and references

### A design document is a module

`design.typ` is a Typst module. It imports the projected library and exports
its content as bindings the aggregate reads:

```typst
#import "../.render/designlib.typ": *

#let title = [Scheduling]

#let body = [
  #section(title: "Foundation", lead: "What this context is for.", body: [
    #goal(title: "Onboard any repository")[…]
  ])
]
```

| Binding      | Contract                                                                                                                                                                                                                |
| ------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `title`      | the chapter's display title; a content block. Optional — the directory name stands in when it is absent                                                                                                                 |
| `body`       | the document's whole content, placed under the chapter heading. This is what the aggregate renders                                                                                                                      |
| `accent`     | optional context ownership tint from the declared accent vocabulary. The aggregate registers it once, so `ctx`, `term`, and glossary ownership chips resolve the same palette without repeating a tint at each citation |
| `index_only` | optional boolean; legal on a multi-context **root** and changes what the foundation contract requires — see §4                                                                                                          |

**The page shell is not the document's to apply.** The aggregate supplies one
shell for the whole layer — the title page, the table of contents, the running
footer, the per-chapter front pages. A `design.typ` exports `body` and calls no
`design-doc`, so a context cannot decide page size, numbering, or colour.

**One exception: a landscape page for a wide figure.** Inside a section body,
`#page(flipped: true)[...]` puts its content on one or more landscape pages
that keep the shell's margins and running footer; the content after it resumes
on a portrait page. `#rotate(-90deg, reflow: true)[...]` turns a block in place
without a page break. Both are layout only: the agent-context projection reads
straight through them, as it does `align`, `block`, `box`, `pad`, `move`,
`scale`, `place`, `stack`, and `columns`. `#hide` is not supported, because the
reader never sees what it hides.

The root design is numbered chapter 1. Every context follows as a numbered
chapter in aggregate order. `section` and `subsection` derive chapter-local
paths, so the tenth section's first subsection in chapter 1 reads `1.10.1`,
while the first section of chapter 2 reads `2.1`. Titles contain no number, and
the derived section anchor continues to depend only on heading text.

The aggregate table of contents groups entries by chapter. A marked chapter row
starts each group; sections and subsections indent beneath it; page numbers stay
aligned at the right edge. The glossary follows the design chapters as a
separate unnumbered reference chapter. Authors do not select chapter marks,
spacing, numbering, TOC depth, or colour.

A **standalone reference page** that is not part of any layer is the one
exception: it is compiled on its own, so it applies its own shell with
`#show: design-doc.with(eyebrow: …, hero_title: …, lede: …, footer: …)`. That
is how `fixtures/gallery.typ` is written.

### A glossary declares a `terms` array

`CONTEXT.typ` exports one binding, `terms`: an array of entries, each carrying
a slug, a title, and a body, **in that order**.

```typst
#let terms = (
  (
    slug: "term-pending-ledger",
    title: [Pending ledger],
    body: [
      The single section of a design document holding every intentionally-open
      state.

      _Avoid_: backlog — implies work queued rather than design running ahead.
    ],
  ),
  (
    slug: "term-behavior-rule",
    title: [Behavior rule],
    body: [A conditional rule stating what a surface does, cited from
      #term("term-pending-ledger") where it runs ahead.],
  ),
)
```

- **Slug**: lowercase; runs of non-alphanumeric characters collapse to single
  hyphens; leading and trailing hyphens stripped. Machine-checked against
  `^term-[a-z0-9]+(-[a-z0-9]+)*$`.
- **One term per slug**, and a slug is **never repurposed** for a different
  concept. Retire the term and mint a new slug; rebinding silently rewrites
  every citation that trusted it. Duplicate slugs across the layer are
  machine-checked.
- **Order is fixed and machine-checked**: `slug`, then `title`, then `body`. An
  entry whose `body` does not follow its `title` is reported by name, and so is
  an entry that does not close with `)` after its body. That second check
  catches two entries fused into one dictionary when the `),` `(` between them
  is lost, typically while resolving a merge.
- **`title` and `body` are content blocks**, so they may carry markup — and
  they may cite other terms and contexts, because the aggregate splices them
  into a document where the library is already in scope. **`CONTEXT.typ`
  imports nothing**; adding an import there is not how the scope arrives.
- **Definition shape** (convention): one or two sentences stating what the
  concept **is** — never what the system does with it.
- **`_Avoid_:` line** (optional, convention): names the rejected synonyms with
  a reason, so a later writer sees why a candidate lost instead of
  re-litigating it.

### ADR anchors — `docs/adr/`

```markdown
# The design layer lives entirely under docs/

<a id="adr-0004"></a>

Colocating layer files beside source made them invisible to the gate's homing
check and let two copies of one context drift. Every layer artifact now has one
declared home under `docs/`.
```

- **Filename**: `NNNN-slug.md` — four digits, then kebab-case.
  Machine-checked against `^[0-9]{4}-[a-z0-9-]+\.md$`.
- **Anchor**: `<a id="adr-NNNN"></a>` on its own line, under the file's first
  `# ` title. Exactly one per file — zero, two, or a malformed one each fail.
- **Lockstep, machine-checked**: the `NNNN` is identical in the filename, in
  the anchor id, and in every citation of it.
- **Title shape** (convention): the title **is** the decision statement. No
  `ADR-NNNN:` prefix in the title text — the number lives in the filename and
  the anchor.
- **Append-only** (convention): a decision is superseded by a **new** ADR that
  links the old one, never rewritten in place. The design document and
  `CONTEXT.typ` are present-tense snapshots; the ADR set is the history.

### Section anchors

A pointer into a section of a design document uses the id derived from its
content-only title: lowercase the title text and collapse runs of
non-alphanumerics to single hyphens. The renderer owns visible numbering.
Changing a chapter's aggregate position therefore changes its visible number
without changing any section anchor or authored cross-reference.

| `section(title: …)`  | Anchor              |
| -------------------- | ------------------- |
| `"The artifact set"` | `#the-artifact-set` |
| `"Pending ledger"`   | `#pending-ledger`   |

### A reference is a call

Cross-references are function calls rather than paths, and that is what makes a
rename a compile error at the citing line instead of a dangling pointer someone
finds later.

```typst
The #term("term-pending-ledger") is read first, and it is owned by
#ctx("scheduling"). A judgement axis renders as #lens-pill("depth").

The decision that homed the layer is #adr(4).
```

| Call                  | Names                          | Resolves against                                                         |
| --------------------- | ------------------------------ | ------------------------------------------------------------------------ |
| `#term("term-slug")`  | a glossary term                | every `CONTEXT.typ` in the layer; renders the term's declared **title**  |
| `#ctx("name")`        | a bounded context              | the context directories the layer holds                                  |
| `#adr(64)`            | a recorded decision, by number | the ADR directory on disk, checked by the gate                           |
| `#lens-pill("depth")` | one of the six judgement axes  | the declared lens enum                                                   |
| `#lnk("dest")[text]`  | an external or markdown target | nothing at compile time; the gate's integrity check resolves it          |
| `#pill("a", "b")`     | a lens combo as one gradient   | the lens enum, auto-sorted into the fixed order                          |
| `#chip[text]`         | a bare inline token            | nothing — the honest rendering of a name that is not declared vocabulary |

**A citation panics at the citing line.** `#term("term-typo")` names a slug no
`CONTEXT.typ` declares, so the compile stops there rather than printing a raw
identifier into running prose that no comparison of the output would catch.
The same holds for `#ctx` against the layer's context directories.

**An ADR is cited by NUMBER, never by path.** Write `#adr(64)`; it renders as
`ADR-0064`, and the gate refuses a number the ADR directory holds no file for.
The number is the whole citation because the ADRs are markdown files outside
the rendered document — there is nothing to jump to inside it, and a hand-typed
path would rot silently the moment a file is renamed while a wrong number is
caught at the citing line.

---

## 3 · The authored format

### The author calls the library — there is no translation step

`design.typ` is the **authored source**, and it calls the projected library
directly. The PDF is **generated** and never hand-edited.

Build it, then gate it:

```sh
nix run github:lostbean/design-layer#aggregate -- docs/design docs/design/design-layer.pdf
nix run github:lostbean/design-layer#units     -- docs/design .
nix run github:lostbean/design-layer#check     -- docs/design .
```

`units` is needed only when the layer declares a `unit` with `paths` (§5).

Nothing stands between what the author wrote and what is checked. There is no
converter reading the source and deciding what call it meant, so a construct
outside the grammar cannot half-convert into something that renders differently
from what it says — an unknown name is an unknown variable, reported at its own
line. A rule that would otherwise have been a second parse over the source is
instead a function signature the compiler enforces where the author writes it.

Generation is deliberately two things at once:

- **Validation**, at two severities. It **fails closed** on an illegal enum
  value, a malformed pending date, a malformed altitude, any reference that
  resolves to nothing, and a `unit` missing a required field or carrying a
  duplicate id or an illegal path — a document that breaks one of these
  produces **no document at all**, because the renderer cannot draw what it
  cannot read. It **reports a guideline** and renders anyway for a missing
  required argument on any other block, a mis-ordered foundation, a root
  foundation missing one of its kinds, mis-ordered clauses, or a clause naming
  a mechanism. The guidance names the rule and what
  was expected on every render; `DESIGN_STRICT=1` turns each into a failure.
- **Normalization** — typesetting and styling come from the library's own
  visual system, applied uniformly. Authors write content; the library owns the
  look.

### Block anatomy — named arguments, not free blobs

Every statement block — `goal`, `no-goal`, `principle`, `invariant` — shares
one anatomy: named arguments carrying the declared fields, then a content block
carrying the body.

```typst
#invariant(
  title: "Every booking names an existing resource",
  enforcement: "mechanism",
)[
  No booking may reference a resource that has been withdrawn.
]
```

- **`title:` is required**: plain text, no links. Both halves of the contract
  are **guidelines** — a missing title is reported by name and the block still
  renders, and the **64 character cap** is reported the same way. (The cap
  counts grapheme clusters, so an accented character costs one.)
- **The body** is the trailing content block, the long description. For an
  `invariant` the body **is** the checkable statement.
- **An unknown argument is a compile failure.** The named parameters _are_ the
  allowed set, so `lense:` for `lens:` stops the render naming the argument,
  rather than being dropped silently into a block that looks right and is
  missing what you wrote.
- **The footer is a declared slot.** `lens` and `enforcement` come from
  arguments and render as furniture in the block's footer. Never scatter them
  through the body, and never fake them as markup in the head row.

A block contract declares the information that must be captured at that point
of a design. When the design needs to capture a new kind of information
reliably, do not free-form it into prose — the contract is what makes the field
checkable.

### Titles are the scannable claim

**Convention**, beyond the machine-checked presence and the length guideline.
The title is what a reader sees before reading the body, so it should carry the
whole statement at a glance. State the assertion, not the topic. Roughly four
to ten words — long enough to mean something, under the 64-character cap.

- Weak: `title: "Concern"` — a topic word; the reader learns nothing until they
  read the body.
- Strong: `title: "One home per concern"` — the claim itself; the body only
  elaborates. Likewise `title: "Make illegal states unrepresentable"` over
  `title: "Invariants"`.

A `*Bold first line*` in the body is **not** a title. It renders as body text.
Titles live in `title:` only.

### A block kind is a function name

The kind and the function that renders it carry **the same name**, spelled
kebab-case: `no-goal` is `#no-goal`, `stat-grid` is `#stat-grid`. There is no
translation table between them, and nothing to look up.

The **one exception** is `figure`, whose function is `#figure-block`, because
`figure` is a Typst builtin and shadowing it would break every document that
uses the builtin.

### The block vocabulary

Each row names its required arguments; the gallery shows each one written out.
The `#contract` constructor is listed with the component-card guidance below
because it shares the component data and rendering anatomy while representing a
named agreement as one standalone full-width card.

| Function                               | Required arguments                                                                           | Use it for                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| -------------------------------------- | -------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `#unit`                                | all eight arguments (§5)                                                                     | one design unit: the same required shape at every depth. **Machine-checked**: `id:`, `title:`, `overview:`, `interface:`, `invariants:`, `side-effects:`, `verification:`, and `paths:` are all required, and a missing one fails the render. The body is optional and holds any other block, including nested units                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| `#workflow`                            | the unit's, less two, plus the rules (§5)                                                    | a unit whose commands, states, and rules are declared once as data. **Machine-checked**; `interface:` and `side-effects:` are derived                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| `#bounded-context`                     | `root:`, `outside:`, `data:`, `shared-rules:`, `workflows:`, and the unit's, less three (§5) | a unit that groups workflows by their key to one root and compares both ends of every message. **Machine-checked**                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| `#goal`                                | `title:`                                                                                     | a pragmatic, practical objective. `lens:` optional                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| `#no-goal`                             | `title:`                                                                                     | an explicit exclusion. The one block whose body may be empty — write `[]`                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| `#principle`                           | `title:`                                                                                     | an aspirational value guiding judgment; `lens:` optional                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| `#invariant`                           | `title:`, `enforcement:`                                                                     | a property that holds at all times. `enforcement:` is the honest label for HOW it is held, never which check holds it                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| `#behavior` + `#given` `#when` `#then` | `title:`, `area:`, `level:`                                                                  | one conditional rule — a context, one event, observable outcomes. `area:` names the confirmed behavior area that owns the rule. The body is clause calls, never prose (§5)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| `#entity` + `#attribute` `#relates`    | `title:`, `kind:`, `owner:`, `lifecycle:`, `domain:`                                         | one entry of a domain-local entity census (§5)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| `#pending-ledger` + `#pending-entry`   | `title:`, `kind:`, `since:` on each entry                                                    | the pending ledger (§4)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| `#cards`                               | `items:`                                                                                     | **the workhorse grid**: `items:` is an array of `(title: …, body: …, tint?: …)`. `cols:`, `tint:`, `size:` optional. The grid `tint:` is the fallback ownership accent; an item's optional `tint:` is validated against the same accent vocabulary and overrides that fallback for that item                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| `#stat-grid` wrapping `#stat-tile`     | `value:`, `label:` on each tile                                                              | a row of KPI numbers read at a glance. Tiles are passed positionally                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| `#info` · `#warning`                   | —                                                                                            | a titled notes panel. `title:` and `tint:` optional; with no tint it falls back to the kind's own colour                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| `#notes`                               | `title:`                                                                                     | a muted aside beside a section's argument, for a caveat that would break the run of prose                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| `#points`                              | —                                                                                            | bullets, one property each, passed positionally. Three sentences per bullet is a guideline                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| `#diagram`                             | `altitude:`, string-labelled `nodes:`                                                        | the default STRUCTURE carrier — what is made of what. Graphviz places nodes, routes edges, and places labels; the framework assigns each node kind its architecture role and flat two-dimensional shape. A node with `sub:` renders its primary and secondary labels on separate lines. `bounded-context` is a direct context-map node role; it is distinct from a group boundary even when both use a box mark. Optional `viewpoint:` names the question independently from altitude. Optional `groups:` records declare nested semantic boundaries as `(id:, label:, kind:, parent?:, tint?:)`. Once a diagram declares any group, **every** node must name a declared `group:`, or the render fails naming the node; a diagram without `groups:` takes no `group:` at all. A node may add `kind:` for its structural shape and `tint:` for known ownership. A dictionary edge `(from:, to:, relation:, label:)` declares a directional `dependency`, `call`, `pubsub`, or `dataflow`; legacy tuple edges remain valid. Group, node, and relation ids are validated within one diagram only. The generated legend renders the actual used group, node, and relation marks from the same carrier mappings as the graph. A pubsub edge states only its labelled direction, not durability, order, or delivery guarantees. Optional `flow: "left-to-right" \| "top-to-bottom"` guides ranks. Use it unless an authored grid carries meaning or a human needs precise visual control. The one drawing kind that takes an altitude |
| `#diagram-native`                      | `altitude:`, `(id:, pos:, label:)` nodes                                                     | the positioned STRUCTURE carrier. It preserves the authored grid and accepts Typst content labels. A node may carry optional `tint:` from the declared accent vocabulary; otherwise it uses the diagram `accent:`. `edges:` is `(from, to, label)`. Use it only where fine control is necessary. The one drawing kind that takes an altitude                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| `#state-machine`                       | `states:`, `transitions:`                                                                    | a MACHINE — states and what moves between them. `states:` is a flat array of strings; `transitions:` is `(from, to, event)`; `initial:` names the entry state and `accepting:` the terminal ones. **Declares no positions** — the carrier solves the layout. No altitude                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| `#sequence`                            | `participants:`, `steps:`                                                                    | an EXCHANGE in time order. `participants:` is `(id:, label:, shape:)`; `steps:` is built from `seq-msg`, `seq-note`, `seq-alt`, `seq-loop`, `seq-opt`. Carries activation, branching, repetition. No altitude                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| `#chart`                               | `kind:` (`bar`\|`column`\|`line`\|`pie`), `points:`                                          | a MAGNITUDE. `points:` is an array of `(label, value)` pairs; a non-numeric value is a hard failure. `bar` reads categories down the side, `column` across the bottom. No altitude                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| `#formula`                             | positional Typst math body                                                                   | a displayed mathematical relation with optional `id:`, `title:`, `caption:`, `accent:`, `numbered:`, and ordered `(symbol, meaning)` pairs in `notation:`. Inline math remains ordinary Typst math in prose; use the block when an expression needs its own hierarchy, notation key, or reference target. No altitude                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| `#pseudocode`                          | `title:`, `steps:`                                                                           | an implementation-neutral procedure. Optional `id:`, `inputs:`, `outputs:`, `caption:`, and `accent:`. Build control flow with `pseudo-step`, `pseudo-return`, `pseudo-if`, `pseudo-for`, and `pseudo-repeat`; the renderer owns keywords and indentation. Use it for internal procedure, never instead of an externally observable behavior rule. No altitude                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| `#md-table`                            | positional column count and cells                                                            | a full-width prose table. The positive column count and cell array must form complete rows; the first row is the semantic header. Bounded content-length proportions allocate the full measure without letting one prose column starve another, and only internal horizontal rules are drawn.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| `#code-block`                          | positional language and source                                                               | a literal snippet, syntax-highlighted by its language                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| `#embedded-svg`                        | `caption:`                                                                                   | a placeholder frame naming a sibling SVG in `file:`. **The file is not read or embedded** — the renderer draws a labelled box, so a missing file does not fail the gate                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| `#figure-block`                        | `caption:`, `uses:`                                                                          | a self-contained drawing carrying renderer markup, for a shape no diagram carrier covers                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| `#contract`                            | `name:`, `mission:`                                                                          | a named integration contract between independently owned units; uses the component card anatomy, renders as one full-width card, and carries a visible `contract` role mark. `accent:` supplies the fallback tint; `tint:` may carry the known domain accent; `lens:`, `body:`, and `answers:` are optional                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     |
| `#coverage`                            | positional rows                                                                              | the breadth axis in the document: `(part, status, why)` per row                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| `#components` + `#component`           | `name:`, `mission:` on each                                                                  | an inventory of independently owned units: one card per component, each optionally carrying the five completeness contracts. `tint:` is optional on each component and overrides the grid accent for that card; `lens:` remains semantic lens furniture and keeps its lens colour                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| `#answers`                             | —                                                                                            | up to five optional completeness contracts for one already named subject: responsibility, interface, interactions, invariants, and failure. This is not literal question-and-answer prose; each present contract stacks its label above its value with a clear gap and stays left-aligned                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| `#section`                             | `title:`                                                                                     | the spine's structure. Optional `lead:`, `visual:`, `notes:`, and `body:` — the body is a NAMED argument here                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| `#subsection`                          | `title:` + a positional body                                                                 | a nested part of a section. Its body is **positional**, not `body:` — `#subsection(title: "Details")[…]`. Passing `body:` fails with "the argument body is positional"                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| `#how-to-read`                         | —                                                                                            | the generated legend panel — it shows each mark rather than naming it                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |

`#components` inventories independently owned implementation units. `#contract`
describes a named agreement between those units and uses the same five
completeness fields inside one full-width card. Use `#answers` for the five
completeness contracts of another already named subject, such as a policy or
recovery behavior; do not invent a component merely to give a subject a card.

`#contract` accepts `name:`, `mission:`, `accent:`, `tint:`, `lens:`, `body:`,
and `answers:`. `accent:` supplies the fallback tint, while `tint:` carries a
known domain accent; the visible `contract` role mark distinguishes the
agreement from a component that implements it.

### Migrating an integration contract

- Upgrade the renderer pin and project the library before changing a host
  layer. The existing `#component`, `#components`, and `#answers` calls remain
  valid, so this migration is selective rather than a bulk rename.
- Replace an `#answers` card only when its subject is a named agreement between
  independently owned units. Give that agreement a `mission:` and move its
  five fields into `answers-data(...)`, preserving the existing domain accent.
- Keep policy and recovery subjects in `#answers`. Render the host layer and
  run its normal gate after the change.

Before:

```typst
#answers(
  title: "Sales boundary",
  accent: accent,
  responsibility: [Supply one confirmed Order and receive Shipment facts.],
  interface: [Request Shipment and receive progress callbacks.],
)
```

After:

```typst
#contract(
  name: "Sales–Fulfillment integration",
  accent: accent,
  mission: "Exchange confirmed Orders and accepted Shipment facts.",
  answers: answers-data(
    responsibility: [Supply one confirmed Order and receive Shipment facts.],
    interface: [Request Shipment and receive progress callbacks.],
  ),
)
```

For a solved `#diagram`, the generated legend is one compact borderless Typst
table/grid under one LEGEND heading, with regular equal-width cells. Each used
group, node, or relation kind places one fixed-size, text-free carrier mark
above its name and short description; all labels stay outside the symbol. A
group cell shows only the carrier's actual boundary stroke, with no fake inner
box. Relation arrows occupy cells in the same grid, and their line and arrow
treatments come from the same Graphviz relation mapping as the diagram. The
legend includes only used kinds and relations, wraps deterministically at a
maximum of five cells per row, and fits normal A4. It does not use Graphviz
whole-legend packing or hardcoded per-kind shapes/layouts; empty and legacy
diagrams remain compatible.

Three things a writer might reach for **do not exist and will not render**: raw
HTML of any kind; stylesheet theming (there are no CSS custom properties
anywhere in the pipeline); and any rendered artifact other than the PDF.

### `#figure-block` is a figure, not an escape hatch

`#figure-block` is the one declared way to carry renderer markup directly, for
a drawing no diagram carrier covers — interface mass, band thickness, a marked
grid of illegal states.

**Machine-checked**: it requires a `caption:` and a non-empty `uses:` list, and
every package named in `uses:` must be one the framework **vendors**. An import
outside that set fails the render, which is what keeps a design layer
reproducible offline. It renders inside a visibly distinct frame naming those
packages, so the exception is legible in the rendered document and not only in
the source.

It is not a way to restyle a statement block, and never a second path for a
node-and-edge graph — that belongs in `#diagram`, where the library
validates every endpoint and the projected tokens colour it.

For a figure that must also project to agent Markdown, pass its body as raw
`typst` source. The PDF evaluates the source as markup; Markdown emits the same
source in a fenced `typst` block, together with the caption and package names.
Write a self-contained snippet: import any required vendored package inside it;
caller-local bindings are not in its evaluation scope. Source errors fail both
outputs. Ordinary content bodies still render to PDF but cannot project because
Typst has already evaluated away their source. Embedded SVGs remain unsupported.

````typst
#figure-block(caption: [A circular region], uses: ("cetz",),
  ```typst
  #import "@preview/cetz:0.4.2"
  #cetz.canvas({
    import cetz.draw: *
    circle((0, 0), radius: 1)
  })
  ```
)
````

Use a longer outer raw delimiter when the snippet contains backticks. Explain
what the drawing means in its caption or adjacent prose so the Markdown reader
does not need to execute the source to understand the architectural claim.

**A richer drawing from explicit coordinates.** The raw body is evaluated on
its own, so nothing the caller defines reaches it — neither a `#let` in
`design.typ` nor the library's tint tokens. Write colours as literals, and keep
them close to the accent palette by hand. Placing every element at an explicit
coordinate keeps the drawing reviewable as a diff:

````typst
#figure-block(caption: [Requests cross the gateway before reaching either store], uses: ("cetz",),
  ```typst
  #import "@preview/cetz:0.4.2"
  #cetz.canvas({
    import cetz.draw: *
    let box-at(pos, name, label, fill) = {
      rect((pos.at(0) - 1.1, pos.at(1) - 0.4), (pos.at(0) + 1.1, pos.at(1) + 0.4),
        name: name, fill: fill, stroke: 0.6pt + rgb("#475569"), radius: 0.1)
      content(name, text(size: 8pt, label))
    }
    box-at((0, 0), "client", [Client], rgb("#e0f2f1"))
    box-at((3.5, 0), "gateway", [Gateway], rgb("#ede9fe"))
    box-at((7, 1), "orders", [Orders store], rgb("#fef3c7"))
    box-at((7, -1), "ledger", [Ledger store], rgb("#fef3c7"))
    line("client.east", "gateway.west", mark: (end: ">"))
    line("gateway.east", "orders.west", mark: (end: ">"))
    line("gateway.east", "ledger.west", mark: (end: ">"))
  })
  ```
)
````

When a drawing has many elements, generating these commands from a coordinate
list with a small script works well; paste the output into the raw body. The
script is a convenience, not part of the layer, and the generated source is
what the reviewer reads. A drawing too wide for the portrait column can sit on
a landscape page, as described under the page shell.

### Inline pills, accents, and lenses

`#lens-pill("depth")` renders that lens's pill mid-sentence. `#pill("state",
"composition")` renders one gradient pill, with the contributing lenses
**auto-sorted into the schema's fixed order** — never the order you wrote them.
The same `lens:` argument is accepted on statement blocks, where it takes
either one name or an array of them.

The six lenses, in their fixed order: `modeling` · `depth` · `composition` ·
`state` · `invariants` · `robustness`. An unknown lens name is
**machine-checked** and fails the render, as does a combo repeating a member.

The six accent tints: `teal` · `violet` · `amber` · `blue` · `rose` · `slate`.

**Two axes, never conflated**: a **tint** marks ownership — a bounded context
binds one tint and keeps it stable across every document that mentions it. A
**lens pill** marks judgment.

The context's optional `accent` binding is the canonical ownership declaration.
The aggregate registers it before chapter bodies and glossary entries render.
An omitted or unknown owner remains neutral; a citation may still provide an
explicit `accent:` override for compatibility.

### The document shell — page identity

A standalone document that is compiled on its own applies the shell itself.
Four arguments carry its identity:

```typst
#show: design-doc.with(
  eyebrow: [Domain overview · Scheduling],
  hero_title: [Scheduling],
  lede: [How a booking is placed, confirmed, and released.],
  footer: [Scheduling · design owned here, vocabulary in CONTEXT.typ, rationale in docs/adr/.],
)
```

- **`eyebrow`** — a micro-caps identity line: the document's position in the
  layer hierarchy.
- **`hero_title`** — the display title, rendered as the hero heading inside the
  masthead. It is an argument rather than a body heading so the whole hero
  composes as one unit.
- **`lede`** — a muted one-to-three-line summary.
- **`footer`** — a colophon line restating the ownership split.

**A `design.typ` inside a layer calls none of this.** It exports `title` and
`body`; the aggregate supplies the shell for the whole layer (§2).

### Numbers and data read at a glance

**Guideline and convention.** A stat value and a chart are glances, not
ledgers.

- **Abbreviate large numbers** in a stat tile: `2.4M`, `1.2B`, `3.5×10⁹` —
  never `2,400,000`. The value is a magnitude the eye takes in, not an
  accountant's figure. An accountant's figure is caught by a guideline.
- **Chart data stays small** — a handful of rows. A chart illustrates one
  point. Many series in one chart reads as noise; a paragraph plus one focused
  chart beats one dense chart.
- **Inline math stays inline** when it is part of a sentence. Use `#formula`
  only when the expression is a named unit a reader should scan, cite, or
  decode through a notation key. A formula states a relation, so it has no
  diagram altitude. An `id: "budget"` creates the reference target
  `@formula-budget`.
- **Pseudocode stays implementation-neutral.** Use `#pseudocode` when a
  consequential procedure or decision process must be understood but choosing
  a programming language would falsely make an implementation decision. Keep
  externally observable outcomes in `#behavior`; pseudocode explains the
  internal logical path. An `id: "selection"` creates the reference target
  `@pseudocode-selection`.
- **Code preserves syntax.** Use `#code-block("language", source)` when the
  exact syntax of an existing interface, configuration, or implementation is
  itself evidence. Use pseudocode when only intent and control flow should
  survive.

---

## 4 · Document-level contracts

The per-block contracts above are checked as each block is called. These are
checked across calls, by state the library carries from one call to the next —
they are properties no single block can see. Each is scoped to **one context**,
so a chapter is judged on its own and never on the strength of the previous
chapter's statements.

### The spine

**Convention, for the root document.** The root design document usually runs in
this order. No check reads section order or section titles.

```
Foundation             goals · no-goals · invariants · principles, in that order
Pending updates        immediately after the foundation; omitted when empty
System at a glance     one diagram of the whole
Progressive breakdown  the units, with selective deeper views
End-to-end walkthrough one real usage path
```

**A context document is not held to the spine.** It may follow it, reorder it,
or carry none of it. `System at a glance` and `End-to-end walkthrough` are not
expected of a context, and a context whose content is its units needs no
section at all.

Two rules about the foundation are checked, each as a guideline that reports
and lets the render finish:

1. **Foundation cardinality — the root document only.** The root is expected
   to carry at least one `goal`, at least one `invariant`, and at least one
   `principle`. Zero or more `no-goal`s. A kind missing from the root's
   finished run of foundation calls is a kind nobody wrote, and the render
   names it. **A context document is never held to this minimum**: it states a
   goal, a no-goal, an invariant, or a principle only when its aims differ
   from the root's, and it may state one kind without the others.
2. **Foundation order — any document.** Whatever foundation statements a
   document carries are expected in the declared order. A `#principle` called
   before an `#invariant` is reported, naming the offending statement's title.

`DESIGN_STRICT=1` turns the two guidelines into hard failures, which is how a
repo that does want the fixed shape enforces them. Typst derives the visible
section sequence from position; authors never write it into a title.

**A unit's body is its own scope.** A foundation statement written inside a
`#unit` body belongs to that unit. Neither rule above reads it: a principle
inside one unit and a goal inside the next are not out of order, and a
statement inside a unit does not count toward the root's minimum.

**Foundation statements are siblings — machine-checked.** A `#goal`,
`#no-goal`, `#invariant`, or `#principle` written inside the body of another
statement (any of those four, or a `#behavior`) fails the render, naming both.
The usual cause is a missing `]`: a later stray `]` closes the first statement,
so the statements in between become its body. After resolving a merge in
`design.typ`, check bracket balance around each resolved hunk.

A root document carrying **no foundation statement at all** is not reported
either: it is a document not carrying a foundation, not one that failed the
minimum.

**The pending section is optional on purpose**: its appearance and disappearance
cause Typst to update the visible sequence without an authored title change.

**The `index_only` exemption.** A multi-context **root** that only indexes its
child contexts exports `#let index_only = true` and is waived from the per-kind
minimum. It then carries only genuinely cross-context foundation and points
down to each context for the rest. The **order** rule still binds whatever
foundation the root does carry.

### Principles and goals are never conflated

**Convention.** A principle is an aspirational, abstract value — "low-entropy
evolution". A goal is a pragmatic, practical objective — "onboard any repo".
The renderer draws them as distinct kinds, so a value written as a goal reads
as a category error to anyone scanning the foundation.

### The pending ledger

A design document may run explicitly ahead of the system. All intentionally-open
state lives in **one place** — the **Pending updates** section, immediately
after the foundation — never as badges scattered through the page. The section
is omitted entirely when empty; an absent ledger states "this page is the
present".

The ledger is one `#pending-ledger` call taking `#pending-entry` values
positionally:

```typst
#pending-ledger(
  pending-entry(
    title: "Release withdraws a confirmed booking",
    kind: "build",
    since: "2026-08-16",
    adr: [#adr(12)],
  )[
    The release transition is designed but not built.
  ],
  pending-entry(
    title: "Who owns a cancelled booking's audit trail",
    kind: "ruling",
    since: "2026-08-20",
  )[],
)
```

Note that the entries are written **without** a leading `#` — inside the
call's argument list they are ordinary expressions, not markup.

Entry fields, all **machine-checked** except the summary:

| Field    | Contract                                                                        |
| -------- | ------------------------------------------------------------------------------- |
| `title:` | required, plain text; the ≤64-character cap is a guideline                      |
| `kind:`  | required; one of `build` · `verify` · `foundation` · `ruling`                   |
| `since:` | required; exactly `YYYY-MM-DD`                                                  |
| `adr:`   | **required on a `build` entry** — the citation of the decision that designed it |
| body     | otherwise optional — a `ruling` entry may be title-only, written `[]`           |

The four kinds:

| Kind         | Means                                                                      |
| ------------ | -------------------------------------------------------------------------- |
| `build`      | designed, not yet built                                                    |
| `verify`     | derived from the system; faithfulness not yet verified                     |
| `foundation` | content the system cannot yield — goals, no-goals, principles need a human |
| `ruling`     | an open owner decision the layer cannot settle                             |

Only `build` must cite an ADR. The other three may predate any decision record,
so their citation is optional.

**`since` is load-bearing, not decorative.** The ledger renders on a **time
axis**: entries place by their date, so aging design debt is visible at a glance
rather than buried in a list. An entry whose date is wrong or guessed misplaces
itself on that axis and misreports how long the layer has run ahead. Date an
entry the day it opens, and never refresh the date to make a ledger look young.

An entry lives in the design document that owns the affected structure — a
domain document for a domain-scoped delta, the root for a cross-cutting one.

### Structural recursion

A deeper view is a nested `#unit` (§5): a unit's body holds its child units,
and nesting is the hierarchy. This structure permits recursion; it does not
require documenting every implementation unit. Stop at the depth justified by
[document-design](../document-design/SKILL.md).

`context`, `unit`, and a nested unit are **depth labels on one node type**, not
different things. The root indexes contexts, a context holds its units, a unit
holds its nested units. The same
ladder names a diagram's altitude — `L1` boundary, `L2` contexts, `L3`
components, `L4` internals — which `#diagram` and `#diagram-native` require on every drawing,
so a reader can tell which zoom level they are looking at before reading the
caption.

Two rules follow, both **convention**:

- **A unit's overview indexes only its own children.** Any reference to a
  non-child unit is an explicit pointer — down, up, or lateral — never a silent
  inclusion and never a silent omission. A spanning "at a glance" that lists
  some off-node units and drops others is an authoring bug: either index every
  off-node unit with a pointer, or scope the section to this unit's children,
  and say which.
- **Recursion is not the file split.** A unit recurses deeply inside one file
  through nested units without any split. Where the recursion breaks into separate
  `design.typ` files is the second-real-vocabulary judgment of §1 — a semantic
  call, not a depth counter.

Overlaid on the tree is a **lateral reference graph**: terms owned by one unit
and cited by others, seams between siblings, and the relationships declared in
the context map. Those edges are cross-references, not the recursion.

---

## 5 · Block reference

`#unit` is the one block with a required shape. Two further block families
carry nested clause calls rather than prose: their bodies are **not** free
content, and the library validates the presence, count, and order of their
children.

### `#unit` — the design unit

A unit states one part of the design in a fixed shape. The shape is the same at
every depth.

```typst
#unit(
  id: "billing-ledger",
  title: "Billing ledger",
  overview: [Records what each customer was charged.],
  interface: (
    [`append(entry)` adds one entry and returns its position.],
    [Emits one `EntryAppended` event per entry.],
  ),
  invariants: ([An entry is never rewritten.],),
  side-effects: (),
  verification: [`cargo test -p ledger`],
  paths: ("src/ledger", "migrations/ledger"),
)[
  Optional body: prose, any other block, and nested units.

  #unit(
    id: "ledger-export",
    title: "Ledger export",
    overview: "Writes a day of entries to the reporting store.",
    interface: ("export(day)",),
    invariants: (),
    side-effects: ("Writes the reporting store.",),
    verification: "None. Exercised in the nightly run only.",
    paths: ("src/ledger/export",),
  )
]
```

**Every argument is required and machine-checked.** A missing one fails the
render naming the unit and the field.

| Argument        | Shape                | Holds                                                                      |
| --------------- | -------------------- | -------------------------------------------------------------------------- |
| `id:`           | string               | a kebab-case slug, unique across the whole layer; the unit's stable anchor |
| `title:`        | string or content    | the unit's name; it becomes the unit's heading                             |
| `overview:`     | string or content    | what the unit is and what it is for                                        |
| `interface:`    | list                 | what the unit exposes to its callers                                       |
| `invariants:`   | list                 | what always holds                                                          |
| `side-effects:` | list                 | what the unit changes outside itself                                       |
| `verification:` | string or content    | a command or a short statement                                             |
| `paths:`        | list of path strings | the repo-relative directories that realize the unit                        |

- **An empty list is a legal answer.** Write `()`; it renders as `None`. A
  field left out is not the same thing and fails. `overview:` and
  `verification:` have no empty form: when there is no verification, say so in
  words.
- **A one-item list needs its trailing comma**: `("one item",)`. Typst reads
  `("one item")` as a string, and the render fails saying so.
- **A list item is a string or a content block.** Use a content block when the
  item carries markup, a citation, or inline code.
- **A field holds prose, and only prose**: text, emphasis, inline code, a
  code block, a link to a URL or a path, a reference, mathematics, and the
  library's inline citations (`#term`, `#ctx`, `#adr`, `#pill`, `#lens-pill`).
  A code block — a fenced block in markup, or `#raw(..., block: true)` — is
  written to the projection and to a folder contract as a fenced block whose
  fence is longer than any run of backticks in it: in `verification:` or
  `overview:` below the field's label, in a list item indented under the
  item's marker. `title:` is the exception: a title is one heading line, and a
  code block there fails the render. Anything else written inside `title:`,
  `overview:`, `verification:`, or one list item fails the render, naming the
  field and the content function: a bullet, numbered, or term list, a
  footnote, a box or any other layout call, a heading, a `context`
  expression. The projection and a folder contract write a text field as a
  paragraph and a list field as one entry per item, so such content has no
  form there. State each point as its own item of
  `interface:`, `invariants:`, or `side-effects:`, and put anything else in
  the unit's body.
- **An unknown argument fails the render**, naming it.
- **`id:`** matches `^[a-z0-9]+(-[a-z0-9]+)*$`. A second unit with the same id
  anywhere in the layer fails the render. `id:` may stand anywhere among the
  arguments; the gate reads it wherever it stands. An id is never repurposed
  for a different unit.
- **The body is optional.** `#unit(...)` with no trailing block is complete.
- **The body holds no `#section` and no `#subsection`.** Both are the
  document's spine and keep their fixed heading level, which would sit above
  the unit that holds them. The render, the projection, and the gate each
  refuse one inside a unit, naming it. Inside a unit, a nested unit carries
  the structure.

**Guidelines**: a title over 64 characters, a list item over three sentences,
and an `overview:` or `verification:` over five sentences are each reported and
block only under strict.

#### Paths

Each entry of `paths:` is one exact repo-relative directory. **Machine-checked
by the renderer**:

- not empty, not absolute, not `.`;
- no `*`, `?`, `[`, `]`, `{`, `}`, or backslash;
- no empty, `.`, or `..` segment, so no leading, trailing, or doubled slash;
- listed at most once in one unit.

**Machine-checked by the gate and by `units`**:

- the path exists in the repository and is a directory;
- it is the path the file system stores: it resolves inside the repository
  root, through no symbolic link, in the spelling its parent directory lists.
  `src/link` where `link` points at `src/a`, and `src/A` for a directory
  stored as `src/a`, each fail naming both paths, so one directory has one
  folder contract;
- it is not `.git` or inside it, and not the layer directory or inside it;
- it is not inside a nested project: a directory that holds its own
  `docs/design/design.typ`, whether or not the run was given it.

Paths are relative to the root the gate is given — the repository root, or a
nested project's own root for that project's layer.

A unit that only groups other units has no code of its own and writes
`paths: ()`. Several units may list one directory, and one unit may list
several.

#### Nesting, headings, and anchors

- A unit nested in another unit's body is its child. The heading level follows
  the nesting: a unit directly in a document body is a section-level heading,
  a unit inside a `#section` body is one level below it, and each nested unit
  is one level below its parent.
- A document has six heading levels and the chapter is the first. In the
  root design document the deepest nesting is five units directly in the
  body, four inside a `#section`, and three inside a `#subsection`.
- The Markdown projection writes the root as the document title and each
  context document as a heading below it, so a context document nests one
  unit fewer: four in the body, three inside a section, two inside a
  subsection.
- One unit deeper fails the render and the projection alike, naming the unit
  and its level.
- The page draws `#section` and `#subsection` at their fixed levels, and the
  projection nests every heading below its host. A section inside a section
  is therefore deeper in the projection than on the page, and a unit there
  can render and still be past the projection's sixth level. The gate's unit
  step applies the projection's rule, so `check` refuses that layer naming
  the unit.
- A heading written in markup keeps the level its `=` signs give it inside a
  section or subsection body. Inside a unit's body it nests below the unit,
  and one pushed past the sixth level fails the render.
- A unit's anchor is `unit-<id>`. `@unit-billing-ledger` references it inside
  the rendered document. `design.typ#unit-billing-ledger` links to it from
  `COVERAGE.md` or another layer file, and the gate's integrity check resolves
  that fragment.

#### Folder contracts — generated `AGENTS.md` regions

The `units` app writes each unit's contract into every directory the unit
lists:

```sh
nix run github:lostbean/design-layer#units -- docs/design .
nix run github:lostbean/design-layer#units -- docs/design . --check
```

For each listed directory it writes **one** generated region in
`<directory>/AGENTS.md`:

```markdown
<!-- design-units:begin -->
<!-- Generated from the design layer by design-units. Do not edit between these markers: change the unit in its Typst source and regenerate. -->
<!-- prettier-ignore-start -->

## Design unit: Billing ledger

Overview: Records what each customer was charged.

Interface:

- `append(entry)` adds one entry and returns its position.
- Emits one `EntryAppended` event per entry.

Invariants:

- An entry is never rewritten.

Side effects: None

Verification: `cargo test -p ledger`

Source: [docs/design/design.typ#unit-billing-ledger](../../docs/design/design.typ#unit-billing-ledger)

Full unit: `nix run github:lostbean/design-layer#context -- docs/design --unit billing-ledger`

<!-- prettier-ignore-end -->
<!-- design-units:end -->
```

- The region holds every unit that lists the directory, in layer order.
- **Text outside the region is never changed.** A file with other content
  keeps it; a new region is appended below it. The file is created when absent.
  The region takes the line ending the file already uses, and a file that ends
  without a newline still ends without one. Removing a region restores the
  file it was added to, byte for byte.
- **A region is recognized by its whole shape**: the begin marker, the
  generated notice, and the opening `prettier-ignore` line, in that order with
  nothing between them, closed by the closing `prettier-ignore` line and the
  end marker. Each is compared exactly and stands alone on its line.
- Spaces at the end of one of those lines and blank lines between two of them
  are read past, so a region a formatter touched is still found. It no longer
  matches a fresh generation: `--check` reports it stale and `units` writes it
  again.
- A marker inside a fenced or indented code block, or inside a raw HTML block
  — `<pre>`, `<details>`, a comment, or any other — is an example and is
  never read: the search for a region's opening lines and the search for its
  closing lines both pass over such a block whole, so a copy shown there is
  neither removed nor taken for the end of a real region. A marker line
  anywhere else that is not part of that shape, a region that is never
  closed — its closing lines deleted — and a second region each make the file
  **malformed**:
  it is reported and left exactly as it is. To recover, delete the region's
  lines, from the begin marker through the end marker, and run `units` again.
- **The target is a regular file in the listed directory.** An `AGENTS.md`
  that is a symbolic link, a directory, or not UTF-8 text is a violation; the
  generator never writes through a link. An `AGENTS.md` in a directory no unit
  lists is read only when it holds a marker.
- **A run writes every folder contract or none.** Every unit path and every
  target is examined first, and one violation leaves every file untouched.
  Every new text is then staged in a temporary file beside its target, and
  only when all are staged is each renamed into place. A failure while staging
  leaves every file as it was; a failure while renaming is reported naming the
  files already replaced and the files not written.
- When `<directory>/CLAUDE.md` does not exist, it is created as a symlink to
  `AGENTS.md`. An existing `CLAUDE.md` is never replaced.
- Removing a path from a unit removes that unit from the directory's region.
  A region no unit lists is removed, with the blank line the generator placed
  above it and nothing else. The file is deleted only when it holds the region
  alone, as the generator created it. A file that was empty before its region
  was written is left empty.
- **The `CLAUDE.md` link is the generator's only in the form it creates**: a
  symbolic link whose target is the bare name `AGENTS.md`. When the region
  leaves the folder and `AGENTS.md` is left with nothing to read — deleted,
  or holding only whitespace — that link is removed. When `AGENTS.md` keeps
  text of its own, the link stays, because it still links something worth
  reading. A `CLAUDE.md` in any other form is never touched.
- **git's spelling of a listed directory is the file system's.** On a file
  system that folds letter case, a directory renamed in case only keeps its
  old spelling in git. A folder contract tracked that way is a violation
  naming both spellings, and it is never removed; rename the directory in git.
- The region is wrapped in `prettier-ignore` markers. A Markdown formatter
  that does not honor them must exclude the listed `AGENTS.md` files, or the
  region stops matching a fresh generation.
- Commit the generated regions and links with the design change.

**The printed command.** The root `design.typ` may export
`#let context_command = "nix run .#design-gate-context --"`, a one-line string
naming the host's own app. The generator appends the layer root and
`--unit <id>`. Without the binding it prints
`nix run github:lostbean/design-layer#context --`. Only the root document
exports it.

`units` exits 0 after writing, 1 on a violation, and 2 on an error. With
`--check` it writes nothing. The gate runs it with `--check` (§6).

**Nested projects.** A directory holding its own `docs/design/design.typ` is a
nested project, and the folder contracts below it belong to its own layer.
`units` never touches one by default: a unit path inside one is a violation,
declared or not, and a region found there is reported and left in place, in
both modes. Pass the argument `check` takes:

```sh
nix run github:lostbean/design-layer#units -- docs/design . --nested-project packages/api
```

| Argument                   | Effect                                                                                                    |
| -------------------------- | --------------------------------------------------------------------------------------------------------- |
| `--nested-project <path>`  | leaves the project out of the outer run, then writes or checks its own layer against the project's root   |
| `--exclude-project <path>` | leaves the project out and does not process it; the gate passes it, because it checks each project itself |

Both are repeatable and take one exact repo-relative path under the rules of
`paths:`. A unit path of the outer layer inside either is a violation.

`units` and the gate both print a **report** of the git-tracked directories no
unit path covers. A directory is listed at the highest level that holds no
unit path; a directory holding files of its own beside a claimed subdirectory
is listed for those files. The layer is not source and is never listed: the
layer directory, the ADR directory, and `CONTEXT-MAP.md` and `COVERAGE.md`
beside the layer directory. The report never changes an exit code, and it is
skipped, with a line saying so, outside a git work tree.

### `#workflow` — a unit whose rules are data

A workflow takes one command at a time: it loads its state and facts, decides,
saves the change, and asks for what happens next. Declare each part once; the
library derives the unit's interface and side effects, the drawn states, and the
rules under each state.

```typst
#workflow(
  id: "loan",
  title: "Loan",
  overview: [Lends one copy of a book.],
  key: (under: ("branch", "copy")),
  commands: (
    (id: "borrow", from: "reader"),
    (id: "return", from: "reader"),
    (id: "remind", from: "loan"),
  ),
  states: ("available", "lent"),
  initial: "available",
  rules: (
    (from: "available", on: "borrow", when: [the reader is a member],
      change: [the reader and the due day], to: "lent", react: ("loan is due",)),
    (from: "lent", on: "remind", to: "lent", react: ("reminder",)),
    (from: "lent", on: "return", to: "available"),
  ),
  refusals: (
    (id: "not-a-member", when: [the reader is not a member]),
    (id: "not-now", when: [the copy is lent, or nobody has it]),
  ),
  facts: ("members",),
  saves: ("loans",),
  effects: (
    (arm: "loan is due", command: "remind", due: [on the due day]),
    (publish: "reminder", to: "post"),
  ),
  invariants: ([A copy has at most one borrower.],),
  verification: [`make test-loans`],
  paths: ("src/loans",),
)
```

`id:`, `title:`, `overview:`, `invariants:`, `verification:`, `paths:`, and the
optional body are the unit's, under the unit's rules: the anchor is
`unit-<id>`, `--unit <id>` selects it, and a listed directory carries its
contract. `interface:` and `side-effects:` are refused, because they are
derived.

| Argument    | Shape                                                 | States                                                   |
| ----------- | ----------------------------------------------------- | -------------------------------------------------------- |
| `key:`      | one of the three forms below                          | how its instances stand to the root                      |
| `commands:` | list of `(id:, from:)`, not empty; optional `answer:` | what arrives, from whom, and what comes back             |
| `states:`   | list of names                                         | the lifecycle; `()` for a workflow that keeps none       |
| `initial:`  | a state                                               | required with states                                     |
| `ends:`     | list of states                                        | the terminal states; optional                            |
| `rules:`    | list of rule records, not empty                       | what each command does                                   |
| `refusals:` | list of `(id:, when:)`                                | why a command that no rule takes is refused              |
| `facts:`    | list of names                                         | data it loads and never saves                            |
| `saves:`    | list of names                                         | data it loads as its state and saves                     |
| `effects:`  | list of effect records                                | what it asks for once the change is saved                |
| `flow:`     | `left-to-right` or `top-to-bottom`                    | direction of the drawn states; chosen by fit when absent |

The key is one of:

- `(at: "household")`: one instance for each root;
- `(under: ("household", "offer"))`: one for each part of a root;
- `(apart: "tariff")`: instances with an identity of their own, with no root.

An effect is one of:

- `(send: "start", to: "switch")`: a command to a workflow of the same context;
- `(arm: "offer expires", command: "expire", due: [after 14 days])`: a deadline,
  which sends the workflow one of its own commands. That command names the
  workflow in `from:`. With `to: "collection"` the deadline sends a command of
  that other workflow of the same context instead. A deadline that sends one of
  several lists them: `command: ("remind", "mark-overdue")`;
- `(publish: "grid-order", to: "grid")`: a message to an outlet outside;
- `(announce: "tariff-started", key: [household])`: an event, to whoever listens.

A rule is `(from:, on:, to:)` with optional `when:` (the guard), `change:`
(what is saved), and `react:` (the effects it asks for, by name). `from:` is one
state or a list of them. Without states, a rule has neither `from:` nor `to:`
and no states are drawn.

These fail the render, naming the workflow:

- a rule naming an undeclared command, state, or effect;
- a command no rule takes, or a declared effect no rule asks for;
- a name in both `facts:` and `saves:`;
- two rules for one state and command unless each has its own `when:`;
- a rule leaving an end, a state never reached from `initial:`, or a state
  that no rule leaves and `ends:` does not list;
- `refusals: ()` while some state has no rule for some command;
- a missing argument, a name declared twice, or an unknown key in a record.

The checks prove that the declaration agrees with itself. They do not decide
whether two different guards exclude each other, and they do not read code.

The drawing names commands only, because guards on arcs shrink it until nothing
can be read, and it leaves out a rule that stays in its state. The rules below it
and the Markdown projection carry everything.

### `#bounded-context` — workflows compared with each other

A bounded context groups the workflows that share data, and checks what no
workflow can check alone: that their keys agree with one root, and that both ends
of each message agree. It is spelled out because `context` is a Typst keyword.

```typst
#let loan = workflow(id: "loan", …)
#let copy = workflow(id: "copy", …)

#bounded-context(
  id: "lending",
  title: "Lending",
  overview: [Decides who has which copy of a book.],
  root: "branch",
  outside: (
    (id: "reader", role: [Borrows and returns copies.]),
    (id: "post", role: [Delivers reminders.]),
  ),
  data: (
    (id: "copies", key: ("branch", "copy"), holds: [Whether it can be lent]),
    (id: "loans", key: ("branch", "copy"), holds: [The reader and the due day],
      refers: ((to: "copies", cardinality: "0..1 : 1",
        on: ("branch", "copy"), by: "foreign-key"),)),
  ),
  shared-rules: (
    (rule: [A withdrawn copy is not on loan.], over: ("copies", "loans"),
      enforcement: "mechanism", by: [a foreign key]),
  ),
  workflows: (loan, copy),
  verification: [`make test-lending`],
  paths: ("src/lending",),
)
```

- `root:` names the part that related keys share. Write `none` for a context
  without one; then every workflow is keyed `apart`.
- `outside:` is everyone the context hears from or publishes to: people, systems,
  other contexts.
- `data:` names what the context stores. `key:` lists the names that identify
  one row, the root first. Never list every column; add `#entity` blocks in the
  body when attributes need their own explanation.
- `refers:` is optional, and is how relational data joins. Each relation is
  written on the data that holds the reference: `to:` the other data,
  `cardinality:` as on `#relates` (`<this> : <other>` over `1`, `0..1`, `n`,
  `0..n`), `on:` the names that join them (`"number = switch"` when they
  differ), and `by:` either `"foreign-key"` or `"query"` for a join that only
  queries make. With at least one relation the page draws the data as a graph
  inside one strong border, which is the context. The data keyed by the root
  stands on a tinted ground within it, and the rest is labelled as not keyed by
  the root. Leave it out when the storage is not relational.
- `shared-rules:` is what every workflow saving the data in `over:` must keep.
  `enforcement:` takes the same values as on `#invariant`, and `by:` names what
  holds it.
- `workflows:` holds the `#workflow` calls themselves. Bind each with `#let`.
  Write the calls in `design.typ`, where the gate reads unit anchors.

Inside a bounded context, `from:` and `to:` are ids: another workflow, someone
outside, or the workflow itself for a deadline of its own. Use a list for several:
`from: ("grid", "clerk")`.

The page draws the workflows in bands by key, from the root outward. What arrives
from outside stands on the left and what leaves on the right. The interface,
invariants, side effects, and who saves and loads each data name are derived.
These fail the render:

- a workflow keyed `at` or `under` another root, or `apart` by the root itself;
- a command sent to a workflow that takes no such command, or does not name its
  sender;
- a command said to come from a workflow that does not send it;
- a `send` to someone outside, or a `publish` to a workflow inside;
- an undeclared party or data name, or one declared and never used;
- a cardinality the keys contradict: `n` on a side whose whole key is joined, or
  on the side a foreign key refers to;
- an entry of `workflows:` that is not a workflow, or a workflow in the body.

Data that two workflows save with no shared rule over it is a **guideline**.

### `#behavior` — the conditional rule

`#behavior` captures what an `#invariant` cannot. An invariant holds at all
times, with no trigger and no actor — "cross-references resolve". A behavior
rule has a context, an event, and an outcome. That distinction is the whole
test for which block to reach for.

```typst
#behavior(
  title: "A duplicate address is refused without disclosure",
  area: "Sign-up",
  level: "interface",
)[
  #given[a visitor is not signed in]
  #when[they submit a sign-up whose address is already registered]
  #then[the sign-up is refused and the offending field is named]
  #then[the response never reveals that the address is already registered]
]
```

**`level:` is required.** The fence that discourages naming a mechanism is
defined per level, so a rule carrying no level is a rule no fence applies to.
Omitting it is reported as a guideline naming the field; the rule still renders.

**`area:` is required** in the same way. It names the confirmed behavior area
that owns the rule, such as a screen, a command surface, or an API, in the
words the layer uses for that surface. It renders as an `area:` chip, so a rule
moved to another section without reconsidering its owner shows the mismatch.
Omitting it is reported as `behavior.missing-field: behavior is missing area`.

**Clause cardinality and order, reported as guidelines:**

| Clause   | Count     | Holds                                                             |
| -------- | --------- | ----------------------------------------------------------------- |
| `#given` | 0..n      | one context each. A rule needing no setup carries none            |
| `#when`  | exactly 1 | the actor's action. Two events are **two rules**, not two clauses |
| `#then`  | 1..n      | one observable outcome each, so each is separately checkable      |

They render and validate in the fixed order `given`, `when`, `then`. A `#then`
before a `#when` is a violation naming both. Each rule's clauses are counted
against that rule and no other, so two sibling behavior blocks never confuse
each other's clauses.

**A rule states the rule, never an example of it.** No concrete values: write
"a baby animal younger than its selling age", not "a rabbit called Fluffy who is
1½ months old". The layer holds the durable rule; concrete values belong in
whatever executable scenarios are derived from it.

#### `level:` — two levels, and a rule belongs to exactly one

| `level:`    | States                                                               | Only this level can express                                                                                                  |
| ----------- | -------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| `interface` | what a person perceives, chooses, and is told — including on failure | interaction over time: progress is visible, an action stays cancellable, the user is never left unable to tell what happened |
| `boundary`  | behavior at the application boundary, in the domain's own language   | integrity: an operation is atomic, idempotent, ordered                                                                       |

A slow upload's "progress is visible and it stays cancellable" is `interface`
and has no boundary form. A transfer's "either both balances move or neither
does" is `boundary` and has no meaningful interface form.

The levels are **not two descriptions of one rule** — they capture different
rules. **Never mirror a rule across both levels**: a mirrored pair invites
filler, and a feature's rules are uneven across levels by design.

#### The fence — name the outcome, never the mechanism

The test is one question: **will this wording need to change if the
implementation does?** If yes, the clause names a mechanism and must be restated
as the observable outcome.

This is **checked per clause and reported as a guideline** — the clause renders
exactly as written and the render names what it found. Wording is the author's
call to make, and the check is honestly declared `enforcement=partial`, because
it is a denylist plus a small set of patterns rather than a proof. A denylist
that blocked the build would refuse correct rules over a word it does not
understand, which is exactly why it reports instead.

- At `level: "interface"` it rejects widget and element ids, CSS selectors and
  class names, component / controller / presenter / view-model / repository /
  DTO names, HTTP status codes, and exact UI copy quoted as the outcome. "the
  offending field is named" is admitted; "the SignupController returns 409" and
  "`#email-input` gains `.is-invalid`" are violations.
- At `level: "boundary"` it rejects the transport and the storage — HTTP verbs
  and status codes, SQL, table and column names, queue and topic names, wire
  formats. The domain's **own** operation and entity names are the correct
  vocabulary here and are admitted: "the registration operation rejects the
  request" is fine; "INSERT into users fails the unique index" is a violation.

**What it cannot catch**: any mechanism named in ordinary words. "the blue
button in the top right" passes the check and is still a fence violation. The
mechanical check raises the floor; a reviewer catches the rest.

### `#entity` — the census of a local domain

A **domain context** is the bounded context owning its local entities, their
relationships, and the state and logic flowing over them. It is homed at its
declared context path, with its own `design.typ` and `CONTEXT.typ`. The context
map identifies the relationship between domains; no context has privileged
ownership of the whole model.

Its census is written one `#entity` call per entity. The body is the attribute
clauses, then the relates clauses — nothing else.

```typst
#entity(
  title: "Booking",
  description: [A reservation for a customer during a requested time window.],
  kind: "aggregate",
  owner: "scheduling",
  lifecycle: "stateful",
  domain: "scheduling",
  tint: "violet",
)[
  #attribute(name: "Requested window", type: "Time window", provenance: "authored")[
    the requested time window, stated by the person booking
  ]
  #attribute(name: "Duration", type: "Elapsed time", provenance: "derived")[
    the duration, computed from the requested window
  ]
  #relates(cardinality: "n : 1")[belongs to one *Customer*]
]
```

**Entity arguments, all required except `id`, `tint`, and `lens`:**

| Argument       | Values                                      | Means                                                         |
| -------------- | ------------------------------------------- | ------------------------------------------------------------- |
| `id:`          | string                                      | optional; stable identity used by linked state fields         |
| `description:` | content or string                           | required; a sentence or short paragraph describing the entity |
| `title:`       | the entity's name                           | required                                                      |
| `kind:`        | `entity` `value-object` `aggregate` `event` | required; see below                                           |
| `owner:`       | free text                                   | required; the unit responsible for it                         |
| `lifecycle:`   | `immutable` `append-only` `stateful`        | required; how it changes over time                            |
| `domain:`      | free text                                   | required; the discovered domain it belongs to                 |
| `tint:`        | one of the six accents                      | optional; the domain's colour                                 |

Omitting any of the six required arguments is reported as a guideline naming
the field, and the card still renders. The reason to fill them all in anyway: a
card missing one renders as a card that simply does not answer that question,
which reads as "not applicable" rather than "never stated".

The four kinds: an **entity** has identity persisting as its attributes change;
a **value object** is defined only by its attributes; an **aggregate** is a
cluster with one root owning its invariants; an **event** is a thing that
happened. The card is filled by its kind, so a reader identifies an entity's
type before reading a word. None of that colouring is authored — it follows
from `kind:` and `lifecycle:`. The two groups inside a card label themselves
from the run of clauses, so the authored source names neither heading.

**Every relationship declares its cardinality**: `cardinality:` is written
`<this> : <other>` and each side is expected to be one of `1`, `0..1`, `n`,
`0..n`. A missing `cardinality:`, a value with no colon, or a side outside that
vocabulary is reported as a guideline naming the offending value; the capsule
renders exactly what you typed, so the reader sees what was written. The shape
of the model then scans down one column.

**Conventions for the census as a whole:**

- **Group by domain, and name the domain even when there is one.** Every entity
  carries `domain:`, and the census's subsections follow those groups. A
  single-domain census still says "this is one domain, and here is what holds it
  together" — otherwise a reader cannot tell whether the question was asked or
  skipped.
- **Give each domain an accent and use it everywhere.** Every entity of one
  domain declares the same `tint:`. Which domain takes which accent is your
  call — domains are discovered per repo, so nothing predefines them — but once
  chosen it is that domain's colour in the census, in the whole-model graph, and
  in any later diagram drawing those entities.
- **State-machine models live OUTSIDE entity blocks**, in the census's own
  lifecycle subsection. Keep one model per distinct lifecycle or state field.
  Multiple independent lifecycle or state fields may therefore have multiple
  models; state combinations that are constrained across fields require
  explicit cross-axis constraints. Include vacant states or revoked-blessing
  transitions only when the domain requires them.
- **The census is a model, not an inventory.** It names the entities whose
  identity and lifecycle the design must respect, not every field an
  implementation will store. Derivable internals stay out.

#### Attribute name, type, and description

- Each `#attribute` models one value. Its `name:` identifies the value, its
  `type:` states a readable domain type, and its body describes its meaning.
- Use domain types such as `Time window`, `Booking reference`, `Elapsed time`,
  or `Allow, block, or review`. Do not substitute storage types such as `string`
  or programming-language expressions such as `Option<UUID>`.
- A composite value may occupy one clause when its domain type is named and its
  component fields are explicit. Independent values need separate clauses.
- Both `name:` and `type:` accept strings or Typst content. Content may reference
  a defined domain type. An unresolved reference still fails compilation.
- Omitting `description:` on an entity or `name:` or `type:` on an attribute
  records a guideline. Strict mode rejects the omission. Existing clauses still
  render without inventing names or types.
- A type that is unknown remains unstated until its domain meaning is settled.
  The renderer does not parse or validate a type language.

#### Provenance — the field that earns the block

Every `#attribute` declares **how its fact arises**. `provenance:` is required,
and the two halves split by severity: a value **outside** the three is
machine-checked and fails the render, because the library has no badge for it,
while **omitting** it is reported as a guideline. An attribute with no
provenance makes no claim about how its fact arises, so the absence is named
rather than defaulted.

| `provenance:` | Means                                                                                                                                   |
| ------------- | --------------------------------------------------------------------------------------------------------------------------------------- |
| `authored`    | a human stated it, so it can be wrong and it drifts                                                                                     |
| `derived`     | computed from other facts and not independently authored; synchronization follows the declared derive-at-read or derive-at-write policy |
| `observed`    | recorded from outside the system, so it describes reality but never authorizes it                                                       |

**Prefer `derived` over `authored`** wherever a human would otherwise author a
claim about something observable — an authored claim about an observable fact is
the attribute most likely to go stale. When deriving, say whether it is
derive-at-read (repairable) or derive-at-write (reproducible). And never let an
`observed` value auto-publish into authoritative state: description is not
authority.

#### Linked state type, attribute, and machine

- A legacy entity, attribute, or state machine without state links remains
  valid. An entity gains an `id:` only when another block must identify it.
- A linked attribute supplies `id:`, `state-type:`, and `state-machine:`
  together. Supplying any one requires all three, and the attribute must be
  inside an entity that supplies `id:`.
- A linked state machine supplies `id:`, `subject:`, `state-field:`, and
  `state-type:` together. `subject:` names the entity, and `state-field:` names
  the attribute within that entity.

```typst
#state-type(
  id: "booking-status",
  title: "Booking status",
  variants: (
    (id: "draft", description: [Not submitted.]),
    (id: "confirmed", description: [Accepted.]),
  ),
)

#entity(
  id: "booking",
  title: "Booking",
  description: [A reservation for a requested time window.],
  kind: "aggregate",
  owner: "scheduling",
  lifecycle: "stateful",
  domain: "scheduling",
)[
  #attribute(
    id: "status",
    name: "Status",
    type: "Booking status",
    provenance: "derived",
    state-type: "booking-status",
    state-machine: "booking-lifecycle",
  )[the current lifecycle state]
]

#state-machine(
  id: "booking-lifecycle",
  subject: "booking",
  state-field: "status",
  state-type: "booking-status",
  states: ("draft", "confirmed"),
  transitions: (("draft", "confirmed", "confirm"),),
  initial: "draft",
  accepting: ("confirmed",),
)
```

- A state type declares only its value set. Each variant is either a string id
  or a record carrying `id:` and an optional `description:`.
- A state machine alone declares transitions, `initial:`, and `accepting:`.
  The state type's variant ids and the machine's states must be equal as sets.
- The aggregate requires unique entity ids, state type ids, and state machine
  ids. An attribute id is unique within its entity and may repeat in another
  entity.
- The aggregate resolves every link and requires the attribute, machine, and
  state type to agree. A linked attribute renders clickable references to the
  state type and state machine.

---

## 6 · The renderer, its version, and the gallery

The renderer travels with the gate as one pinned Nix flake input. A render
resolves nothing at run time and gives the same result in CI, in a sandbox, and
on a laptop. That input is bumped deliberately, and the look and the block
contracts move with it.

- **When the pinned input is bumped, re-render every design document.** A bump
  can change how a block draws even when no contract moved, so the re-render is
  part of the bump, not a follow-up to it. Review the rendered diff before
  accepting it.
- **The gallery is the drift tripwire.** `fixtures/gallery.typ` calls
  every function the library projects for authoring, and a self-test renders it
  on every change and reads the marks back off the page, so an upstream change
  that alters the look fails there rather than silently in a host's document.
  It is the reference to diff against.
- **A function absent from the gallery is not covered by that tripwire** —
  which is why the gallery is kept complete: every function, and every
  important variant.

The gate proves the rendered PDF is fresh by regenerating it and comparing,
so a stale artifact is reported rather than trusted:

```sh
nix run github:lostbean/design-layer#check -- docs/design .
```

That composite runs four things in sequence and exits 0 clean, 1 on a
violation, 2 on an error: render freshness, token coverage, layer integrity,
and the unit checks. The unit checks fail on a unit path that does not exist,
a folder contract that differs from a fresh generation, and a folder contract
in a directory no unit lists. The gate never rewrites a stale region; run
`units` to regenerate. A layer that declares no unit passes these checks
unchanged. Two further entry points sit beside it — the author-requested
guideline sweep, and the schema-to-library projection:

```sh
nix run github:lostbean/design-layer#lint    -- docs/design
nix run github:lostbean/design-layer#project -- <schema.json> <out-dir>
```

`lint` compiles the layer with every guideline promoted to an error and reports
the first that fires — the same escalation `DESIGN_STRICT=1` performs. It is
deliberately not part of `check`: a guideline names a document that could be
organized more conventionally, and blocking a commit on one would collapse the
distinction between the two classes of rule.

`lint` is not how you find out which guidelines fired. `check` and `aggregate`
already report every one of them, naming the rule, the offending item, and what
was expected, and end with a count summary. `lint` changes the severity, not
the visibility.

The declared vocabulary — every block contract, every enum, the anchor patterns
— lives in one schema, which travels inside the same bundle and is **projected**
into the library each compile imports. Nothing is copied into a host repo, so
there is no local copy to drift. To read the schema this skill describes:

```sh
cat "$(nix build --no-link --print-out-paths github:lostbean/design-layer#gate-bundle)/schema/design-schema.json"
```

### Reading the layer as Markdown

The `context` app projects the layer to Markdown for an agent:

```sh
nix run github:lostbean/design-layer#context -- docs/design
nix run github:lostbean/design-layer#context -- docs/design --manifest
nix run github:lostbean/design-layer#context -- docs/design --section 1.2
nix run github:lostbean/design-layer#context -- docs/design --unit billing-ledger
nix run github:lostbean/design-layer#context -- docs/design --path src/ledger/entry.rs
```

| Selector         | Prints                                                                                 |
| ---------------- | -------------------------------------------------------------------------------------- |
| `--section ADDR` | the heading subtree at a manifest address                                              |
| `--unit ID`      | one unit: its contract, its body, and its nested units, and nothing that follows it    |
| `--path PATH`    | every unit whose `paths:` contain the path or a parent directory of it, in layer order |

- The modes `--estimate`, `--manifest`, `--preview`, `--section`, `--unit`,
  and `--path` are mutually exclusive. The three selectors accept `--output`
  and `--expect-digest`.
- `--path` takes one repo-relative path. A leading `./` and a trailing `/` are
  dropped; an absolute path, a `..` segment, or a character the schema's
  `unit_contract.path_forbidden_characters` lists is a usage error. The path
  need not exist: matching compares path segments.
- A unit nested inside another selected unit is printed once, inside its
  parent.
- An unknown unit id, and a path no unit governs, exit 2.
- When the layer declares units, the manifest carries a `units` list with each
  unit's `id`, `title`, `address`, `parent`, `document`, and `paths`.
- The projection requires `docs/COVERAGE.md`, and `docs/CONTEXT-MAP.md` in a
  multi-context layer. The gate's unit checks do not.

### Reviewing changes between revisions

Use the pinned review app or its forwarded name in the host flake.

```sh
review_dir=$(mktemp -d)
nix run .#review -- docs/design --base origin/main \
  -o "$review_dir/design-review.pdf"
```

The app writes one PDF: each changed part with the old design on the left and
the new design on the right, after an index of the changed parts. Pass two
layer directories or two standalone Typst files to compare explicit inputs.
Use `--format json` for the `design-review/v1` schema, in which each change
names the part that draws it. A unique, stable `review-id:` on `diagram` or
`diagram-native` lets the review follow the diagram across sections. IDs start
with a letter or digit and allow letters, digits, underscores, and hyphens.

In PR CI, check out the PR head with full history, compute its merge base with
the PR base commit, and pass that SHA to `--base`. Write the review under the
runner's temporary directory and upload the PDF as a file of its own.
Link it from the check summary. Adapt the
[GitHub Actions example](https://github.com/lostbean/design-layer/blob/main/.github/workflows/design-review.yml)
to the host's pinned app and layer path. On the pull request that adopts the
layer, the base has no layer: the review lists every record as added and shows
every part beside an empty side.

Passing the gate means the layer is **well-formed**. It does not mean the
design is right.
