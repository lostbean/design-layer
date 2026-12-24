// ---- the bounded context: workflows, their data, and who they talk to ----
//
// One workflow can only be checked against itself. What a reader of a context
// needs is what holds BETWEEN them: that a command somebody sends is a command
// somebody takes, that the data two workflows write has a rule both keep, and
// who stands outside. Each of those is a fact stated twice — once at each end
// — so each can be compared, and this block compares them.
//
// THE WORKFLOWS ARE AN ARGUMENT, not something found in the body. A workflow
// buried in a body would have to be searched for, and one the search missed
// would be drawn and never checked. As a list, every entry is a workflow or
// the call fails; one written in the body directly is refused.
//
// THE ROOT COMES FIRST. A context may have a root, the part its related keys
// share, and each workflow says how its instances stand to it: at the root,
// under it, or apart. So the sheet is read from the root outward, and a key
// that names another root than the context's is a contradiction this block can
// see and one workflow alone cannot.
//
// EVERYTHING DRAWN IS DERIVED. The page is a sheet (`sheet.typ`), the anatomy
// a workflow uses too, and the Markdown projection writes the same facts as
// tables.
//
// It is `bounded-context` because `context` is a Typst keyword.
#import "schema.typ": *
#import "tokens.typ": *
#import "rules.typ": *
#import "semantic.typ": *
#import "visuals.typ": md-table
#import "sheet.typ": *
#import "census.typ": CARDINALITY
#import "unit.typ": _unit-with
#import "workflow.typ": (
  _wf-armed, _WF-KEYS, _wf-key-means, _wf-key-shown, _wf-list, _wf-name,
  _wf-record, _wf-text, _wf-unique,
)

#let _bc-fail(id, msg) = _fail("bounded-context", repr(id) + " " + msg)

// The facts of each workflow call in `value`, read from the mark it leaves.
#let _bc-marks(value) = {
  if type(value) != content { return () }
  if value.func() == metadata {
    let held = value.value
    if type(held) == dictionary and "design-workflow" in held {
      return (held.design-workflow,)
    }
    return ()
  }
  let fields = value.fields()
  if "children" in fields { return fields.children.map(_bc-marks).flatten() }
  if "body" in fields { return _bc-marks(fields.body) }
  if "child" in fields { return _bc-marks(fields.child) }
  ()
}

#let _bc-known(id, where, noun, name, names) = {
  if name not in names {
    _bc-fail(id, where + " names undeclared " + noun + " " + repr(name)
      + ". Declared: " + names.map(repr).join(", ", default: "none"))
  }
}

// A key is read against the root the context states.
#let _bc-check-key(id, root, w) = {
  let (kind, parts) = w.key
  if root == none {
    if kind != "apart" {
      _bc-fail(id, "has no root, and workflow " + repr(w.id) + " is keyed "
        + kind + " " + repr(parts.first()) + ". Without a root every workflow "
        + "stands apart")
    }
    return
  }
  if kind == "apart" and parts.first() == root {
    _bc-fail(id, "has root " + repr(root) + ", and workflow " + repr(w.id)
      + " is keyed apart by it. One instance for each root is keyed at it")
  }
  if kind != "apart" and parts.first() != root {
    _bc-fail(id, "has root " + repr(root) + ", and workflow " + repr(w.id)
      + " is keyed " + kind + " " + repr(parts.first()))
  }
}

// EVERY MESSAGE HAS TWO ENDS. Between two workflows both are written here, so
// both are checked: what one sends the other takes, and what one says it is
// sent, the other sends. Someone outside has only the end this context states.
//
// The effect says which side its other end is on: a send and a deadline stay
// inside, and a publish leaves.
#let _bc-check-messages(id, workflows, outside) = {
  let ids = workflows.map(w => w.id)
  let by-id(name) = workflows.find(w => w.id == name)
  let used = ()
  let named(where, parties) = {
    if parties == none {
      _bc-fail(id, where + " is prose. Inside a bounded context it names a "
        + "workflow or someone outside by id, as a string")
    }
  }
  for w in workflows {
    for c in w.commands {
      let where = "workflow " + repr(w.id) + " from of " + repr(c.id)
      named(where, c.parties)
      for party in c.parties {
        _bc-known(id, where, "party", party, ids + outside)
        used.push(party)
      }
      for party in c.parties.filter(p => p in ids) {
        let sent = by-id(party).effects.any(e => w.id in e.parties and (
          (e.kind == "send" and e.id == c.id)
            or (e.kind == "arm" and c.id in e.commands)
        ))
        if not sent {
          _bc-fail(id, "workflow " + repr(w.id) + " takes " + repr(c.id)
            + " from " + repr(party) + ", which does not send it")
        }
      }
    }
    for e in w.effects {
      let where = "workflow " + repr(w.id) + " " + e.kind + " " + repr(e.id)
      if e.kind == "publish" {
        named(where, e.parties)
        for party in e.parties {
          _bc-known(id, where, "party outside", party, outside)
          used.push(party)
        }
      }
      if e.kind not in ("send", "arm") { continue }
      named(where, e.parties)
      let (commands, does) = if e.kind == "send" { ((e.id,), " sends ") } else {
        (e.commands, " arms deadline " + repr(e.id) + ", which sends ")
      }
      for (party, command) in e.parties.map(p => commands.map(c => (p, c))).join() {
        _bc-known(id, where, "workflow", party, ids)
        let taken = by-id(party).commands.find(c => c.id == command)
        if taken == none {
          _bc-fail(id, "workflow " + repr(w.id) + does + repr(command)
            + " to " + repr(party) + ", which takes no such command")
        }
        if taken.parties == none or w.id not in taken.parties {
          _bc-fail(id, "workflow " + repr(w.id) + does + repr(command)
            + " to " + repr(party) + ", which does not name it in from")
        }
      }
    }
  }
  for name in outside {
    if name not in used {
      _bc-fail(id, "declares " + repr(name)
        + " outside, and no workflow hears from it or publishes to it")
    }
  }
}

#let _bc-or-dash(names) = if names.len() == 0 { [—] } else { names.join(", ") }
#let _bc-ids(names) = if names.len() == 0 { _sheet-quiet[—] } else { _sheet-ids(names) }

// What a workflow takes from outside, and what of it leaves the context.
#let _bc-inbound(w, outside) = {
  w.commands.map(c => (c.id, c.parties.filter(p => p in outside)))
    .filter(m => m.at(1).len() > 0)
}
#let _bc-outbound(w) = w.effects.filter(e => e.kind in ("publish", "announce"))

// Workflows in the order the root is read: at it, under it, apart from it.
// Within one key they keep the order the author gave.
#let _bc-by-key(flows) = {
  let bands = ()
  for kind in _WF-KEYS {
    for w in flows.filter(w => w.key.kind == kind) {
      let i = bands.position(b => b.key == w.key)
      if i == none { bands.push((key: w.key, flows: (w,))) } else {
        bands.at(i).flows.push(w)
      }
    }
  }
  bands
}

#let _bc-map(root, flows, outside) = {
  let rows = ()
  for band in _bc-by-key(flows) {
    rows.push[#_wf-key-shown(band.key) #_sheet-quiet[· #_wf-key-means(band.key)]]
    for w in band.flows {
      let sent = w.effects.filter(e => (
        e.kind == "send" or (e.kind == "arm" and e.to != w.id)
      ))
      rows.push((
        _sheet-in(_bc-inbound(w, outside).map(((name, from)) => (
          name, [from #from.join(", ")],
        ))),
        {
          link(label(UNIT-CONTRACT.anchor_prefix + w.id), text(
            size: RENDERER-TITLE, weight: "bold", fill: _INSIDE.darken(25%), w.title,
          ))
          block(above: 4pt, below: 0pt, w.overview)
          for e in sent {
            block(above: 5pt, below: 0pt)[#_sheet-quiet[sends] #if e.kind == "arm" { _wf-armed(e) } else { _sheet-id(e.id) } #_sheet-quiet[to] #e.parties.join(", ")#if e.kind == "arm" [ #_sheet-quiet[when] #e.id #_sheet-quiet[is due]]]
          }
        },
        _sheet-out(_bc-outbound(w).map(e => (
          e.id, if e.kind == "announce" [event, by #e.note] else [to #e.parties.join(", ")],
        ))),
      ))
    }
  }
  _sheet-crossing((
    [Commands from outside],
    if root == none [Workflows, with no root] else [Workflows, rooted on #text(fill: INK, root)],
    [Published and announced],
  ), rows)
}

// ---- how the data joins -------------------------------------------------
//
// A context stored in relational tables says how they relate: at the level of
// keys and joins, never of every column. A relation is written on the data
// that holds the reference.
//
// THE KEYS ALREADY SAY PART OF IT, so a stated cardinality is compared with
// them. A join over all of a key finds at most one row on that side, and a
// foreign key always finds at most one row of what it refers to. A `n` on such
// a side is a contradiction and not a matter of style.
#let _BC-JOINS = ("foreign-key", "query")

// "number = switch" joins two names; "tariff" is the same name on both sides.
#let _bc-join-names(on) = {
  let sides = on.split("=").map(s => s.trim())
  (sides.first(), sides.last())
}

#let _bc-relations(id, data) = {
  let ids = data.map(d => d.id)
  let relations = ()
  for d in data {
    let where = "data " + repr(d.id) + " refers"
    let refers = d.at("refers", default: ())
    _wf-list(id, where, refers, kind: "bounded-context")
    for (i, r) in refers.enumerate() {
      let where = where + "[" + str(i) + "]"
      _wf-record(id, where, r, ("to", "cardinality", "on", "by"),
        kind: "bounded-context")
      _bc-known(id, where, "data", r.to, ids)
      if r.by not in _BC-JOINS {
        _bc-fail(id, where + ".by is " + repr(r.by) + " — expected "
          + "\"foreign-key\" when the database keeps it, or \"query\" when "
          + "only a join does")
      }
      let sides = if type(r.cardinality) == str {
        r.cardinality.split(":").map(s => s.trim())
      } else { () }
      if sides.len() != 2 or sides.any(s => s not in CARDINALITY) {
        _bc-fail(id, where + ".cardinality is " + repr(r.cardinality)
          + " — expected \"<this> : <other>\" with each side one of "
          + CARDINALITY.join(", "))
      }
      _wf-list(id, where + ".on", r.on, empty: false, kind: "bounded-context")
      _wf-unique(id, where + ".on", r.on, kind: "bounded-context")
      let names = r.on.map(_bc-join-names)
      if names.flatten().any(n => n == "") or r.on.any(n => n.split("=").len() > 2) {
        _bc-fail(id, where + ".on is " + repr(r.on) + " — expected names such "
          + "as \"tariff\", or \"number = switch\" when they differ")
      }
      let (here, there) = sides
      let other = data.find(o => o.id == r.to)
      let many(side) = side in ("n", "0..n")
      if many(here) and d.key.all(k => k in names.map(n => n.first())) {
        _bc-fail(id, where + " joins over the whole key of " + repr(d.id)
          + ", so at most one of it stands there, and cardinality says "
          + repr(here))
      }
      if many(there) and other.key.all(k => k in names.map(n => n.last())) {
        _bc-fail(id, where + " joins over the whole key of " + repr(r.to)
          + ", so at most one of it stands there, and cardinality says "
          + repr(there))
      }
      if many(there) and r.by == "foreign-key" {
        _bc-fail(id, where + " is a foreign key, which refers to at most one "
          + repr(r.to) + ", and cardinality says " + repr(there))
      }
      let relation = (
        from: d.id, to: r.to, here: here, there: there, on: r.on, by: r.by,
      )
      if relations.any(o => (o.from, o.to, o.on) == (d.id, r.to, r.on)) {
        _bc-fail(id, where + " repeats a relation to " + repr(r.to))
      }
      relations.push(relation)
    }
  }
  relations
}

#let bounded-context(
  id: none, title: none, overview: none, root: auto, outside: none,
  data: none, shared-rules: none, workflows: none, verification: none, paths: none,
  ..rest,
) = {
  if not _wf-name(id) {
    _fail("bounded-context", "is missing id — it is a unit, and its anchor "
      + "and its folder contract resolve against the id")
  }
  for (name, _) in rest.named() {
    _bc-fail(id, "has unknown attribute " + name + "= — a bounded context "
      + "derives interface, invariants, and side-effects from its workflows "
      + "and shared-rules")
  }
  if rest.pos().len() > 1 { _bc-fail(id, "takes one optional body") }
  let body = rest.pos().at(0, default: none)
  if root != none and not _wf-name(root) {
    _bc-fail(id, "is missing root — name the part its related keys share, as "
      + "in \"household\", or write none when nothing is shared")
  }
  let list(field, value, empty: true) = _wf-list(id, field, value,
    empty: empty, kind: "bounded-context")
  let record(where, value, required, optional: ()) = _wf-record(id, where,
    value, required, optional: optional, kind: "bounded-context")
  let unique(field, names) = _wf-unique(id, field, names,
    kind: "bounded-context")
  list("outside", outside)
  list("data", data)
  list("shared-rules", shared-rules)
  list("workflows", workflows, empty: false)

  if _bc-marks(body).len() > 0 {
    _bc-fail(id, "holds a workflow in its body, where nothing would check it "
      + "against the others — pass it in workflows")
  }
  let flows = workflows.enumerate().map(((i, w)) => {
    let marks = _bc-marks(w)
    if marks.len() != 1 {
      _bc-fail(id, "workflows[" + str(i) + "] is not one workflow(...) call")
    }
    marks.first()
  })
  for w in flows { _bc-check-key(id, root, w) }
  for (i, n) in outside.enumerate() {
    let where = "outside[" + str(i) + "]"
    record(where, n, ("id", "role"))
    if not _wf-text(n.role) { _bc-fail(id, where + ".role is empty") }
  }
  let outside-ids = outside.map(n => n.id)
  unique("workflows and outside", flows.map(w => w.id) + outside-ids)
  _bc-check-messages(id, flows, outside-ids)

  for (i, d) in data.enumerate() {
    let where = "data[" + str(i) + "]"
    record(where, d, ("id", "key", "holds"), optional: ("refers",))
    list(where + ".key", d.key, empty: false)
    unique(where + ".key", d.key)
    if not _wf-text(d.holds) { _bc-fail(id, where + ".holds is empty") }
  }
  let data-ids = data.map(d => d.id)
  unique("data", data-ids)
  let relations = _bc-relations(id, data)
  for w in flows {
    for name in w.facts {
      _bc-known(id, "workflow " + repr(w.id) + " facts", "data", name, data-ids)
    }
    for name in w.saves {
      _bc-known(id, "workflow " + repr(w.id) + " saves", "data", name, data-ids)
    }
  }
  let savers(name) = flows.filter(w => name in w.saves).map(w => w.id)
  let readers(name) = flows.filter(w => name in w.facts).map(w => w.id)
  for name in data-ids {
    if savers(name).len() + readers(name).len() == 0 {
      _bc-fail(id, "declares data " + repr(name)
        + ", and no workflow loads or saves it")
    }
  }

  for (i, r) in shared-rules.enumerate() {
    let where = "shared-rules[" + str(i) + "]"
    record(where, r, ("rule", "over", "enforcement", "by"))
    for key in ("rule", "by") {
      if not _wf-text(r.at(key)) { _bc-fail(id, where + "." + key + " is empty") }
    }
    list(where + ".over", r.over, empty: false)
    for name in r.over { _bc-known(id, where + ".over", "data", name, data-ids) }
    _enum("bounded-context", "enforcement", r.enforcement, ENFORCEMENTS)
  }
  for name in data-ids {
    let shared = savers(name)
    if shared.len() > 1 and shared-rules.all(r => name not in r.over) {
      _guide("bounded-context.shared-data", "bounded context " + repr(id)
        + " lets " + shared.join(", ") + " save " + repr(name)
        + ", and no rule covers it. Expected: the rule each of them keeps, and "
        + "what holds it.")
    }
  }

  let held(r) = [#r.enforcement: #r.by]
  // The page draws a sheet. The projection writes what the unit's own sections
  // do not already say: the root, how each workflow is keyed, who is outside,
  // and the data.
  let model = if context-projection {
    [*Root.* #if root == none [none] else { root }]
    md-table(4, ([Workflow], [Key], [Takes], [Asks for]) + _bc-by-key(flows).map(
      band => band.flows.map(w => (
        w.id, [#band.key.kind #band.key.parts.join(" / ")],
        w.commands.map(c => c.id + " from " + c.parties.join(", ")).join("; "),
        w.effects.map(e => (
          if e.kind == "arm" {
            "deadline " + e.id + if e.to != w.id { ", " + e.commands.join(" or ") + " to " + e.to }
          }
          else if e.kind == "announce" { "event " + e.id }
          else { e.id + " to " + e.parties.join(", ") }
        )).join("; ", default: "—"),
      )),
    ).flatten())
    if outside.len() > 0 {
      md-table(2, ([Outside], [Role]) + outside.map(n => (n.id, [#n.role])).flatten())
    }
    if data.len() > 0 {
      md-table(5, ([Data], [Key], [Holds], [Saved by], [Loaded as a fact by])
        + data.map(d => (
          d.id, d.key.join(", "), [#d.holds],
          _bc-or-dash(savers(d.id)), _bc-or-dash(readers(d.id)),
        )).flatten())
    }
    if relations.len() > 0 {
      md-table(5, ([Relation], [Cardinality], [To], [Joined on], [Kept by])
        + relations.map(r => (
          r.from, r.here + " to " + r.there, r.to, r.on.join(", "),
          if r.by == "query" [queries only] else [foreign key],
        )).flatten())
    }
  }
  let sheet = paths => {
    _sheet-masthead("context",
      if root == none [no root] else [rooted on #strong(root)], id, overview)
    _bc-map(root, flows, outside-ids)
    if outside.len() > 0 {
      _sheet-part([Outside], _sheet-table((3.2cm, 1fr), (), outside.map(n => (
        _sheet-id(n.id), n.role,
      ))))
    }
    if data.len() > 0 {
      _sheet-part([Data], if relations.len() > 0 {
        _sheet-relations(id, root, data, relations)
      })
      _sheet-table((2.1cm, 2.9cm, 1fr, 2.7cm, 3cm), (
        [Name], [Key], [Holds], [Saved by], [Loaded as a fact by],
      ), data.map(d => (
        _sheet-id(d.id), d.key.join(", "), d.holds, _bc-or-dash(savers(d.id)),
        _bc-or-dash(readers(d.id)),
      )))
    }
    if shared-rules.len() > 0 {
      _sheet-part([Shared rules], _sheet-table((1fr, 3.4cm, 5.6cm), (
        [Rule], [Over], [Held by],
      ), shared-rules.map(r => (
        r.rule, _bc-ids(r.over),
        [#text(weight: "bold", fill: ENFORCEMENT-COLOR.at(r.enforcement).darken(20%), r.enforcement) \ #r.by],
      ))))
    }
    _sheet-closing((), verification, paths)
  }
  _unit-with(
    sheet,
    id: id, title: title, overview: overview,
    interface: flows.map(w => _bc-inbound(w, outside-ids).map(((name, from)) => (
      [#raw(w.id) takes #raw(name), from #from.join(", ")]
    ))).sum(),
    invariants: shared-rules.map(r => [#r.rule Over #r.over.join(", "), held by #held(r)]),
    side-effects: flows.map(w => _bc-outbound(w).map(e => (
      if e.kind == "announce" [#raw(w.id) announces #raw(e.id), keyed by #e.note]
      else [#raw(w.id) publishes #raw(e.id) to #e.parties.join(", ")]
    ))).sum(),
    verification: verification, paths: paths,
    model + body + workflows.join(),
  )
}
