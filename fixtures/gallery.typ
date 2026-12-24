// gallery.typ — the live demonstration of the authoring surface.
//
// This is a DRIFT TRIPWIRE rather than documentation: widget-coverage asserts
// that every function the library projects for authoring appears here, and
// that this file renders. A function with no gallery coverage is not covered
// by the drift check, so a regression in it ships unnoticed.
//
// It is rendered on its own rather than folded into an aggregate: it is a
// reference document an adopter browses, not a context of anyone's design
// layer.
//
// The library is imported from the projection made beside this file at check
// time, so the gallery always demonstrates the CURRENT projection rather than
// a copy that could drift.
#import ".render/designlib.typ": *

#show: design-doc.with(
  hero_title: [The block gallery],
  lede: [Every function a design.typ calls, rendered once, so a change in any
    one of them is visible in a diff of this document.],
  footer: [Generated from the projected library — never hand-styled.],
)

#section(
  title: "How this file is read",
  lead: "A section is the unit: a muted lead, one visual, then the body.",
  visual: how-to-read(),
  body: [
    A design document calls these functions directly. The author writes words
    and structure; every visual decision lives in the library, so nothing here
    is styled at the call site.

    #points(
      [A bullet holds one property.],
      [Three sentences is the budget. A fourth is a new bullet.],
      [Plain prose beside bullets is legal, and better when the sense is a
        chain of causes.],
    )
  ],
)

#section(
  title: "The foundation statements",
  lead: "Four kinds share one anatomy, so a reader learns the shape once.",
  body: [
    #goal(title: "Author content, never styling", lens: "composition")[
      The authored file carries words and structure. A reviewer reading a diff
      reads the claim, not the presentation.
    ]

    #no-goal(title: "A general document system")[
      This renders design layers. A different kind of document is a different
      tool's problem.
    ]

    #principle(title: "One name per concept", lens: ("modeling", "composition"))[
      A block kind and the function rendering it carry the same name, so there
      is nothing to translate and nothing to look up.
    ]

    #block(breakable: false)[
      #subsection(title: "Enforcement and evidence")[
        #invariant(
          title: "Every diagram edge names a declared node",
          enforcement: "mechanism",
        )[
          The library checks each endpoint against the declared node ids, so an
          edge to nowhere stops the compile instead of rendering a missing line.
        ]

        #notes(title: "On enforcement labels")[
          The `enforcement` argument is required. A convention labelled honestly
          beats a mechanism claimed falsely, and an omitted label claims nothing
          while looking like a claim.
        ]
      ]
    ]
  ],
)

#section(
  title: "The diagram",
  lead: "Nodes, semantic boundaries, and typed relations are data; the solver lays out this graph.",
  visual: diagram(
    altitude: "L2",
    viewpoint: "context-ownership",
    title: "the authoring surface over one library",
    caption: [A design document calls the library directly, so there is no
      conversion step between what was written and what is checked. Boundary
      labels name what each enclosing group means.],
    groups: (
      (id: "framework", label: "Design framework", kind: "domain", tint: "teal"),
      (id: "authoring", label: "Authoring", kind: "subdomain", parent: "framework", tint: "violet"),
      (id: "renderer", label: "Renderer", kind: "bounded-context", parent: "authoring", tint: "blue"),
      (id: "adopter", label: "Adopter", kind: "domain", tint: "slate"),
    ),
    nodes: (
      (id: "typ", label: "design.typ", sub: "authored", kind: "entity", group: "authoring", tint: "violet"),
      (id: "schema", label: "design-schema", sub: "declared", kind: "value-object", group: "renderer", tint: "blue"),
      (id: "context", label: "bounded context", sub: "owns vocabulary", kind: "bounded-context", group: "renderer", tint: "blue"),
      (id: "lib", label: "designlib", sub: "projected", kind: "component", group: "renderer", tint: "blue"),
      (id: "pdf", label: "one document", kind: "external-system", group: "adopter"),
    ),
      edges: (
      (from: "typ", to: "lib", relation: "call", label: "called directly"),
      (from: "schema", to: "lib", relation: "dependency", label: "declares projection"),
      (from: "context", to: "lib", relation: "dependency", label: "owns contract"),
      (from: "lib", to: "pdf", relation: "dataflow", label: "renders document"),
    ),
  ),
  body: [
    Altitude states the depth. Viewpoint states the question answered at that
    depth. A group declares one semantic boundary, a node kind selects its
    framework architecture role and Graphviz shape, and a dictionary edge
    declares one directional relation. Graphviz solves placement but does not
    define those roles. Separate diagrams do not share an identity registry.
  ],
)

#section(
  title: "The positioned diagram",
  lead: "Coordinates carry this drawing's reading order.",
  visual: diagram-native(
    altitude: "L3",
    title: "the explicit left-to-right path",
    nodes: (
      (id: "author", pos: (0, 0), label: [author]),
      (id: "review", pos: (1, 0), label: [review]),
      (id: "publish", pos: (2, 0), label: [publish]),
    ),
    edges: (
      ("author", "review", "submits"),
      ("review", "publish", "accepts"),
    ),
  ),
  body: [
    Use the positioned carrier only when an authored grid is part of the
    meaning or precise visual control is necessary.
  ],
)

#section(
  title: "Units and their answers",
  lead: "A component answers five questions; absent answers stay absent.",
  body: [
    #components(
      component(
        name: "projector",
        tint: "violet",
        lens: "composition",
        mission: "Turns the declared schema into the library.",
        body: [Primary component prose uses the renderer body size.],
        answers: answers-data(
          responsibility: [One schema in, one library out.],
          failure: [Refuses a schema missing a required vocabulary.],
        ),
      ),
      component(
        name: "library",
        tint: "blue",
        lens: "invariants",
        mission: "Holds every block contract as a signature.",
        answers: answers-data(
          responsibility: [Validate one block, then render it.],
          invariants: [An enum value outside its declared set panics.],
        ),
      ),
      component(
        name: "aggregate",
        lens: "state",
        mission: "Assembles the contexts into one document.",
      ),
    )

    #components(
      cols: "3",
      component(name: "schema", mission: "Declares the vocabulary."),
      component(name: "renderer", mission: "Draws the declared structure."),
      component(name: "gate", mission: "Checks the rendered document."),
    )

    #answers(
      title: "The gate",
      responsibility: [Decide pass or fail on a whole layer.],
      interface: [Three commands: project, aggregate, check.],
      interactions: [Reads the schema; runs the renderer.],
      invariants: [A stale rendered document fails the check.],
      failure: [Exit 1 on a violation, exit 2 on a missing tool.],
    )

    #block(breakable: false)[
      #contract(
        name: "The projection contract",
        accent: "rose",
        mission: "Keep the declared schema and projected library aligned.",
        lens: "composition",
        answers: answers-data(
          responsibility: [Project the schema into the callable library.],
          interface: [The schema and library compile as one contract.],
          failure: [A projection mismatch stops the render.],
        ),
      )
    ]
  ],
)

#section(
  title: "The design unit",
  lead: "One required shape at every depth; an empty list says none.",
  body: [
    A unit answers the same five questions wherever it sits, and names the
    directories that realize it. Every other block is optional and lives in
    its body, where a nested unit is the next level down.

    #unit(
      id: "gallery-renderer",
      title: "Renderer",
      overview: [Turns an authored layer into one PDF and one Markdown
        projection, from the same calls.],
      interface: (
        [`render <layer-root> <out.pdf>` writes the document.],
        [`context <layer-root> --unit <id>` prints one unit.],
      ),
      invariants: (
        [A value outside a declared vocabulary fails the render.],
      ),
      side-effects: (),
      verification: [`nix flake check`],
      paths: (),
    )[
      A grouping unit lists no path of its own. Its parts do.

      #unit(
        id: "gallery-library",
        title: "Block library",
        overview: "Holds every block contract as a function signature.",
        interface: ("One function per block kind.",),
        invariants: (),
        side-effects: (),
        verification: "The self-tests compile a fixture that breaks each rule.",
        paths: ("lib", "schema"),
      )
    ]
  ],
)

#section(
  title: "Workflows",
  lead: "A workflow is a unit whose rules are data.",
  body: [
    #workflow(
      id: "gallery-tariff-switch",
      title: "Tariff switch",
      overview: [Moves a household to the tariff of an offer it accepted.],
      key: (at: "household"),
      commands: (
        (id: "start", from: [the offer workflow]),
        (id: "debt-answered", from: [billing]),
        (id: "reviewed", from: [a person]),
        (id: "grid-answered", from: [the grid operator]),
        (id: "withdraw", from: [the household]),
        (id: "time-up", from: ("gallery-tariff-switch",)),
      ),
      states: (
        "new", "checking", "review", "asking-grid", "scheduled",
        "active", "refused", "withdrawn",
      ),
      initial: "new",
      ends: ("active", "refused", "withdrawn"),
      rules: (
        (from: "new", on: "start", to: "checking", react: ("debt-question",)),
        (from: "checking", on: "debt-answered", when: [there is no debt],
          to: "asking-grid", react: ("grid-order",)),
        (from: "checking", on: "debt-answered", when: [the debt is small],
          to: "review", react: ("review waits",)),
        (from: "checking", on: "debt-answered", when: [the debt is large],
          to: "refused"),
        (from: "review", on: "reviewed", when: [approved], to: "asking-grid",
          react: ("grid-order",)),
        (from: "review", on: "reviewed", when: [rejected], to: "refused"),
        (from: "review", on: "time-up", to: "refused"),
        (from: ("checking", "review"), on: "withdraw", to: "withdrawn"),
        (from: "asking-grid", on: "grid-answered", when: [accepted],
          change: [the first month is fixed], to: "scheduled"),
        (from: "asking-grid", on: "grid-answered", when: [refused],
          to: "refused"),
        (from: "scheduled", on: "time-up", to: "active",
          react: ("tariff-change",)),
      ),
      refusals: ((id: "not-now", when: [the state does not take it]),),
      facts: ("offers",),
      saves: ("switches",),
      effects: (
        (publish: "debt-question", to: [billing]),
        (publish: "grid-order", to: [the grid operator]),
        (send: "tariff-change", to: [the contract workflow]),
        (arm: "review waits", command: "time-up", due: [after 5 days]),
      ),
      invariants: ([A household has at most one open switch.],),
      verification: [The rules are tested without a database.],
      paths: (),
    )

    #workflow(
      id: "gallery-tariff-sale",
      title: "Tariff sale",
      overview: [Puts a tariff on sale. It keeps no lifecycle, so it declares
        no states.],
      key: (apart: "tariff"),
      commands: ((id: "offer-tariff", from: [an operator]),),
      states: (),
      rules: (
        (on: "offer-tariff", when: [the prices are new],
          change: [the tariff is stored]),
      ),
      refusals: ((id: "tariff-exists", when: [the id is taken]),),
      facts: (),
      saves: ("tariffs",),
      effects: (),
      invariants: (),
      verification: [The rules are tested without a database.],
      paths: (),
    )

    #bounded-context(
      id: "gallery-lending",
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
      workflows: (
        workflow(
          id: "gallery-loan",
          title: "Loan",
          overview: [Lends one copy and takes it back.],
          key: (under: ("branch", "copy")),
          commands: (
            (id: "borrow", from: "reader"),
            (id: "return", from: "reader"),
            (id: "remind", from: "gallery-loan"),
          ),
          states: ("available", "lent"),
          initial: "available",
          rules: (
            (from: "available", on: "borrow", when: [the copy can be lent],
              to: "lent", react: ("loan is due", "loan is lost")),
            (from: "lent", on: "remind", change: [one more reminder], to: "lent",
              react: ("loan is due", "reminder")),
            (from: "lent", on: "return", to: "available", react: ("inspect",)),
          ),
          refusals: ((id: "not-available", when: [somebody has the copy]),),
          facts: ("copies",),
          saves: ("loans",),
          effects: (
            (arm: "loan is due", command: "remind", due: [on the due day]),
            (publish: "reminder", to: "post"),
            (send: "inspect", to: "gallery-copy"),
            (arm: "loan is lost", command: "write-off", to: "gallery-copy", due: [60 days after the due day]),
          ),
          invariants: (),
          verification: [The rules are tested without a database.],
          paths: (),
        ),
        workflow(
          id: "gallery-copy",
          title: "Copy",
          overview: [Decides whether a returned copy can be lent again.],
          key: (under: ("branch", "copy")),
          commands: (
            (id: "inspect", from: "gallery-loan"),
            (id: "write-off", from: "gallery-loan"),
          ),
          states: (),
          rules: (
            (on: "inspect", change: [the condition of the copy], react: ("copy-inspected",)),
            (on: "write-off", change: [that the copy is lost]),
          ),
          refusals: (),
          facts: (),
          saves: ("copies",),
          effects: ((announce: "copy-inspected", key: [branch and copy]),),
          invariants: (),
          verification: [The rules are tested without a database.],
          paths: (),
        ),
      ),
      verification: [The gallery renders.],
      paths: (),
    )
  ],
)

#section(
  title: "Magnitudes and breadth",
  lead: "A tile states a fact; a coverage row states a decision.",
  body: [
    #stat-grid(
      stat-tile(value: "2.4M", label: "words rendered", delta: "+12%", dir: "up"),
      stat-tile(value: "93", label: "gate assertions"),
      stat-tile(value: "3", label: "silent failures caught", delta: "-2", dir: "down"),
    )

    #subsection(title: "Coverage")[
      Every row carries a status, and a row that is not `captured` states why,
      so an absence is a recorded decision rather than an oversight.

      #coverage(
        ("scripts/design-aggregate", "captured", "Rendered by this document."),
        ("flake.nix", "standard", "Conventional Nix packaging."),
        ("LICENSE", "out-of-scope", "Not a designed subsystem."),
      )
    ]
  ],
)

#pending-ledger(
  pending-entry(
    title: "The context map is still authored by hand",
    kind: "build",
    since: "2026-08-23",
    adr: [#adr(65)],
  )[
    The context map and the coverage map are markdown files kept beside the
    layer they index, so each can disagree with what it indexes. Generating
    them from the Typst sources would remove the disagreement rather than
    check for it.
  ],
  pending-entry(
    title: "The mechanism fence catches only a denylist",
    kind: "verify",
    since: "2026-08-23",
  )[
    A behavior clause must state an observable outcome rather than the
    mechanism producing it. The check matches a list of implementation-shaped
    words and a few id patterns, so it is labelled partial: a mechanism
    described in ordinary words passes it.
  ],
)

#section(
  title: "Cross references",
  lead: "A reference is a call, so a rename is a compile error.",
  body: [
    A context is named with #ctx("design-layer"), or explicitly tinted with
    #ctx("design-layer", accent: "teal"), a term with
    #term("term-pending-ledger"), and a judgement axis with
    #lens-pill("robustness"). A decision is cited by number — #adr(65) — and
    the number is the whole citation: the gate resolves it against the files on
    disk, so a citation of a decision that does not exist is caught at the
    citing line, where a hand-typed path would rot silently on a rename.

    Each of those is a #chip[chip] — the one inline primitive they share,
    tinted by what it names. Written bare it carries no tint, which is the
    honest rendering of a token that names no declared vocabulary.

    A judgement axis also renders as a standalone #pill("robustness") pill, and
    a combination of two sorts itself into the declared enum order:
    #pill("modeling", "composition"). An external destination is written as a
    #lnk("https://typst.app", "link") that carries its own tone.
  ],
)

#section(
  title: "The entity census",
  lead: "An entity states what it is made of and how it sits against others.",
  body: [
    #block(breakable: false)[
      #entity(
        title: "Design layer",
        description: [The authored model and the document rendered from it.],
        kind: "aggregate",
        owner: "the author",
        lifecycle: "stateful",
        domain: "documentation",
      )[
        #attribute(name: "Notation", type: "Authoring notation", provenance: "authored")[
          The notation the layer is written in.
        ]
        #attribute(name: "Rendered document", type: [Design document], provenance: "derived")[
          The rendered document, produced by the renderer and never hand-edited.
        ]
        #relates(cardinality: "1 : 0..n")[
          A layer holds many contexts, and a context belongs to exactly one layer.
        ]
      ]
    ]

    #entity(
      title: "Rendered layer",
      description: [The document produced from the authored layer.],
      kind: "entity",
      owner: "the renderer",
      lifecycle: "append-only",
      domain: "documentation",
      tint: "blue",
    )[
      #attribute(name: "Pages", type: [Rendered pages], provenance: "derived")[
        The pages produced by the renderer.
      ]
    ]

    The two groups label themselves from the run of clauses, so the authored
    source names neither heading.
  ],
)

#section(
  title: "Behavior rules",
  lead: "A rule is a context, one event, and the outcomes a reader can observe.",
  body: [
    #behavior(
      title: "A stale rendered document fails the check",
      area: "Mechanical repository commands",
      level: "interface",
    )[
      #given[The layer's sources have changed since the document was rendered.]
      #when[The gate runs its freshness check.]
      #then[The check reports the document as stale and exits non-zero.]
      #then[No rendered artifact is written, so nothing reads as having passed.]
    ]
  ],
)

#section(
  title: "Admonitions, cards, and tables",
  lead: "Each shape carries one job, and the tint says which.",
  body: [
    #info(title: "What a gate proves")[
      A freshness check proves render-matches-render. It never proves
      render-matches-source, and stating the limit is what keeps the claim
      honest.
    ]

    #warning(title: "A degrading check", tint: "amber")[
      A check whose helper is missing can report SKIP and still exit 0. That is
      worse than no check, because it reports success.
    ]

    #block(breakable: false)[
      #cards(
        cols: "2",
        tint: "blue",
        items: (
          (title: "Invariant", tint: "rose", body: [A rule whose violation makes the model
            wrong. It panics. This long explanation keeps the explicit two-column
            contract visible even when automatic layout would prefer one column.]),
          (title: "Guideline", tint: "teal", body: [A rule of style. It is silent unless the
            author asks for it. This long explanation keeps the explicit
            two-column contract visible even when automatic layout would prefer
            one column.]),
        ),
      )
    ]

    #md-table(
      3,
      (
        [*Phase*], [*Reads*], [*Decides*],
        [assert], [the authored source], [document-level contracts],
        [compile], [the generated typst], [per-block contracts],
        [freshness], [the committed document], [whether it is current],
      ),
    )

    #text(size: 6.5pt, weight: "bold", tracking: 0.4pt, fill: luma(95))[
      PROSE WITH A COMPACT STATUS
    ]
    #md-table(
      2,
      (
        [*Explanation*], [*Status*],
        [A compact final column leaves the remaining measure to the explanation.], [ready],
        [A second row proves the divider without closing the outside edge.], [held],
      ),
    )

    #text(size: 6.5pt, weight: "bold", tracking: 0.4pt, fill: luma(95))[
      FIVE-COLUMN DECISION MATRIX
    ]
    #md-table(
      5,
      (
        [*Concern*], [*Owner*], [*State*], [*Consequence*], [*Record*],
        [Rendering], [library], [active], [The table fills the measure while compact columns retain content width.], [ADR-0123],
        [Validation], [gate], [required], [Malformed rows fail before the renderer can imply missing cells.], [ADR-0124],
      ),
    )

    #text(size: 6.5pt, weight: "bold", tracking: 0.4pt, fill: luma(95))[
      SINGLE-COLUMN REGISTER
    ]
    #md-table(
      1,
      (
        [*Declared behavior*],
        [The single track consumes the complete measure.],
        [The first row remains a semantic table header.],
      ),
    )

    #code-block("bash", "nix run .#check -- docs/design .")
  ],
)

#section(
  title: "Plots and figures",
  lead: "A chart states a magnitude; a figure carries renderer markup.",
  body: [
    #chart(
      kind: "column",
      title: "rules by kind",
      accent: "blue",
      points: (("invariant", 31), ("guideline", 12), ("fence", 7)),
      caption: [A column chart reads its categories across the bottom.],
    )

    #chart(
      kind: "bar",
      title: "coverage rows by status",
      accent: "teal",
      points: (("captured", 24), ("standard", 5), ("out-of-scope", 2)),
    )

    #chart(
      kind: "line",
      title: "decisions recorded, by version",
      accent: "violet",
      unit: "ADRs",
      points: (("v1", 12), ("v2", 34), ("v3", 71)),
    )

    #chart(
      kind: "pie",
      title: "where the lines live",
      accent: "amber",
      points: (("library", 2240), ("scripts", 2621), ("schema", 900)),
    )

    #figure-block(
      caption: [A figure names the vendored packages it uses, so a render stays
        offline-reproducible.],
      uses: ("cetz",),
      ```typst
      #text(size: 8pt, fill: luma(110))[a drawing would sit here]
      ```,
    )

    #embedded-svg(caption: [An external drawing], file: "diagram.svg")[]
  ],
)

#section(
  title: "A wide figure on a landscape page",
  lead: "A drawing too wide for the column takes a landscape page; the shell's footer stays.",
  body: [
    The figure below is drawn from explicit coordinates in a raw `typst` body.
    Nothing the caller defines reaches that body, so its colours are literals.

    #page(flipped: true)[
      #figure-block(
        caption: [Requests cross the gateway before reaching either store.],
        uses: ("cetz",),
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
        ```,
      )
    ]

    Portrait pages resume after the landscape page. A block can also turn in
    place without a page break:

    #rotate(-90deg, reflow: true)[#text(size: 8pt)[rotated in place]]
  ],
)

#section(
  title: "Equations and formulas",
  lead: "Native mathematics carries the same hierarchy and reading aids as every other design unit.",
  visual: block(width: 100%, breakable: false)[
    Inline mathematics remains part of prose: the availability target is
    $A >= 0.999$. An expression that needs a name, notation key, caption, or
    stable target becomes a formula block.

    #formula(
      id: "availability-budget",
      title: "Availability budget",
      numbered: true,
      accent: "violet",
      notation: (
        ([$A$], [availability over the observation window]),
        ([$D$], [accumulated downtime]),
        ([$T$], [total observation time]),
      ),
      caption: [The expression makes the shared reliability budget explicit;
        subsystem targets may refine it but cannot silently redefine it.],
    )[
      $ A = 1 - frac(D, T) $
    ]
  ],
)

#section(
  title: "Implementation-neutral procedures",
  lead: "Pseudocode makes consequential control flow explicit without choosing a programming language.",
  visual: pseudocode(
    id: "accept-one-change",
    title: "Accept one coherent change",
    inputs: ([a durable work order], [the current repository state]),
    outputs: ([an accepted change], [actionable findings]),
    accent: "teal",
    steps: (
      pseudo-step([read the design brief and its acceptance evidence]),
      pseudo-for([criterion], [the acceptance criteria], (
        pseudo-if(
          [the criterion can be observed],
          (pseudo-step([bind the criterion to one check]),),
          otherwise: (pseudo-return([a clarification request]),),
        ),
      )),
      pseudo-repeat(
        [the gate is green],
        (
          pseudo-step([implement one coherent change]),
          pseudo-step([run the complete gate]),
        ),
      ),
      pseudo-return([the accepted change]),
    ),
    caption: [Keywords, indentation, branches, and loops belong to the renderer;
      the author supplies only the procedure's meaning.],
  ),
)

#section(
  title: "The sequence",
  lead: "A sequence is ordered by time, and says when a party is active.",
  visual: sequence(
      title: "a work order, from dispatch to accepted change",
      accent: "violet",
      participants: (
        (id: "coder", label: "coder", shape: "control"),
        (id: "wo", label: "work-order", shape: "participant"),
        (id: "gate", label: "the gate", shape: "boundary"),
        (id: "repo", label: "repository", shape: "database"),
      ),
      steps: (
        seq-msg("coder", "wo", "dispatch one chunk", activate: true),
        seq-note("wo", [the brief is durable], side: "right"),
        seq-loop("until the gate is green", (
          seq-msg("wo", "repo", "write the change"),
          seq-msg("wo", "gate", "run the gate"),
          seq-alt(
            "the gate passes",
            (seq-msg("gate", "wo", "green", dashed: true),),
            otherwise: (
              seq-msg("gate", "wo", "violation", dashed: true),
              seq-msg("wo", "repo", "repair"),
            ),
          ),
        )),
        seq-msg("wo", "coder", "deliver", dashed: true, deactivate: true),
        seq-opt("the delivery is bounced", (
          seq-msg("coder", "wo", "re-dispatch with findings"),
        )),
      ),
      caption: [Activation, branch, repetition, and an optional block —
        the constructs a node-and-edge drawing cannot state.],
    ),
)

#section(
  title: "The state machine",
  lead: "A machine declares states and transitions, never positions.",
  visual: block(width: 100%, breakable: false)[
    #state-type(
      id: "issue-state",
      title: "Issue state",
      variants: (
        "needs_triage", "needs_info", "ready_for_agent",
        "in_progress", "done", "wontfix",
      ),
    )

    #entity(
      id: "issue",
      title: "Issue",
      description: [A tracked unit of work.],
      kind: "entity",
      owner: "the tracker",
      lifecycle: "stateful",
      domain: "delivery",
    )[
      #attribute(
        id: "state",
        name: "State",
        type: "Issue state",
        provenance: "derived",
        state-type: "issue-state",
        state-machine: "issue-lifecycle",
      )[The issue's current lifecycle state.]
    ]

    #state-machine(
      id: "issue-lifecycle",
      subject: "issue",
      state-field: "state",
      state-type: "issue-state",
      title: "an issue, from intake to its two terminals",
      accent: "amber",
      initial: "needs_triage",
      accepting: ("done", "wontfix"),
      states: (
        "needs_triage", "needs_info", "ready_for_agent",
        "in_progress", "done", "wontfix",
      ),
      transitions: (
        ("needs_triage", "needs_info", "request-info"),
        ("needs_info", "needs_triage", "info-received"),
        ("needs_triage", "ready_for_agent", "brief"),
        ("ready_for_agent", "in_progress", "start"),
        ("in_progress", "done", "deliver"),
        ("in_progress", "wontfix", "abandon"),
        ("needs_triage", "wontfix", "reject"),
      ),
      caption: [The carrier solves the layout, draws the initial marker, and
        rings each accepting state.],
    )
  ],
)

#section(
  title: "End-to-end walkthrough",
  lead: "A prose-only section is legal, and this one demonstrates it.",
  body: [
    An author writes a `design.typ` beside its `CONTEXT.typ`. Each file is a
    module exporting a title and a body, so nothing in it decides page size,
    numbering, or colour.

    The aggregate discovers each context, imports it as a module, and places
    its body under a chapter heading. The result is one document with one table
    of contents, and the gate proves it is current by rendering it again and
    comparing the bytes.

    A section that reaches for narrative rather than a diagram is not a
    failure of the document. The spine mandates a walkthrough, and a
    walkthrough is a sequence carried in sentences, so the `visual` argument
    is optional and this section supplies none.
  ],
)
