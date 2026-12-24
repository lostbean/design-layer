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
// EVERYTHING DRAWN IS DERIVED, by calling the blocks that already exist: a
// `diagram`, two or three `md-table` calls, and the `unit` that holds them.
// So the page and the Markdown projection cannot disagree about it, and this
// kind needs no projection of its own.
//
// It is `bounded-context` because `context` is a Typst keyword.
#import "schema.typ": *
#import "tokens.typ": *
#import "rules.typ": *
#import "semantic.typ": *
#import "native.typ": diagram
#import "visuals.typ": md-table
#import "unit.typ": unit
#import "workflow.typ": (
  _wf-list, _wf-name, _wf-parties, _wf-record, _wf-text, _wf-unique,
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

// EVERY MESSAGE HAS TWO ENDS. Between two workflows both are written here, so
// both are checked: what one sends the other takes, and what one says it is
// sent, the other sends. A neighbor has only the end this context states.
#let _bc-check-messages(id, workflows, neighbors) = {
  let ids = workflows.map(w => w.id)
  let parties = ids + neighbors
  let by-id(name) = workflows.find(w => w.id == name)
  let used = ()
  for w in workflows {
    for (list, ends) in ((w.commands, "sender"), (w.sends, "to")) {
      for item in list {
        let where = "workflow " + repr(w.id) + " " + ends + " of " + repr(item.id)
        if item.parties == none {
          _bc-fail(id, where + " is prose. Inside a bounded context it names "
            + "a workflow or a neighbor by id, as a string")
        }
        for party in item.parties {
          _bc-known(id, where, "party", party, parties)
          used.push(party)
        }
      }
    }
    for s in w.sends {
      for party in s.parties.filter(p => p in ids) {
        let taken = by-id(party).commands.find(c => c.id == s.id)
        if taken == none {
          _bc-fail(id, "workflow " + repr(w.id) + " sends " + repr(s.id)
            + " to " + repr(party) + ", which takes no such command")
        }
        if w.id not in taken.parties {
          _bc-fail(id, "workflow " + repr(w.id) + " sends " + repr(s.id)
            + " to " + repr(party) + ", which does not name it as a sender")
        }
      }
    }
    for c in w.commands {
      for party in c.parties.filter(p => p in ids) {
        let sent = by-id(party).sends.any(s => s.id == c.id and w.id in s.parties)
        if not sent {
          _bc-fail(id, "workflow " + repr(w.id) + " takes " + repr(c.id)
            + " from " + repr(party) + ", which does not send it")
        }
      }
    }
  }
  for name in neighbors {
    if name not in used {
      _bc-fail(id, "declares neighbor " + repr(name)
        + ", and no workflow hears from it or sends to it")
    }
  }
}

// One arrow per pair of parties, naming everything that crosses it. A message
// a workflow sends itself — a deadline — is left to that workflow's own
// machine: a loop on every box says nothing about how the context cooperates.
#let _bc-arrows(workflows, neighbors) = {
  let arrows = (:)
  let messages = ()
  for w in workflows {
    for c in w.commands {
      for party in c.parties.filter(p => p in neighbors) {
        messages.push((party, w.id, c.id))
      }
    }
    for s in w.sends {
      for party in s.parties { messages.push((w.id, party, s.id)) }
    }
  }
  for (from, to, name) in messages {
    if from == to { continue }
    let key = repr((from, to))
    let arrow = arrows.at(key, default: (from, to, ()))
    arrow.at(2).push(name)
    arrows.insert(key, arrow)
  }
  arrows.values()
}

#let _bc-or-dash(names) = if names.len() == 0 { [—] } else { names.join(", ") }

#let bounded-context(
  id: none, title: none, overview: none, root: none, neighbors: none,
  data: none, shared-rules: none, workflows: none, verification: none, paths: none,
  flow: "left-to-right", ..rest,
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
  let body = rest.pos().at(0, default: [])
  if not _wf-text(root) {
    _bc-fail(id, "is missing root — state what divides its data, or say that "
      + "nothing does")
  }
  let list(field, value, empty: true) = _wf-list(id, field, value,
    empty: empty, kind: "bounded-context")
  let record(where, value, required, optional: ()) = _wf-record(id, where,
    value, required, optional: optional, kind: "bounded-context")
  let unique(field, names) = _wf-unique(id, field, names,
    kind: "bounded-context")
  list("neighbors", neighbors)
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
  for (i, n) in neighbors.enumerate() {
    let where = "neighbors[" + str(i) + "]"
    record(where, n, ("id", "role"), optional: ("kind",))
    if not _wf-text(n.role) { _bc-fail(id, where + ".role is empty") }
  }
  let neighbor-ids = neighbors.map(n => n.id)
  unique("workflows and neighbors", flows.map(w => w.id) + neighbor-ids)
  _bc-check-messages(id, flows, neighbor-ids)

  for (i, d) in data.enumerate() {
    let where = "data[" + str(i) + "]"
    record(where, d, ("id", "key", "holds"), optional: ("refers",))
    for key in ("key", "holds") {
      if not _wf-text(d.at(key)) { _bc-fail(id, where + "." + key + " is empty") }
    }
  }
  let data-ids = data.map(d => d.id)
  unique("data", data-ids)
  for d in data {
    let refers = d.at("refers", default: ())
    list("data " + repr(d.id) + " refers", refers)
    for name in refers {
      _bc-known(id, "data " + repr(d.id) + " refers", "data", name, data-ids)
    }
  }
  for w in flows {
    for name in w.reads {
      _bc-known(id, "workflow " + repr(w.id) + " reads", "data", name, data-ids)
    }
    for name in w.writes {
      _bc-known(id, "workflow " + repr(w.id) + " writes", "data", name, data-ids)
    }
  }
  let writers(name) = flows.filter(w => name in w.writes).map(w => w.id)
  let readers(name) = flows.filter(w => name in w.reads).map(w => w.id)
  for name in data-ids {
    if writers(name).len() + readers(name).len() == 0 {
      _bc-fail(id, "declares data " + repr(name)
        + ", and no workflow reads or writes it")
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
    let shared = writers(name)
    if shared.len() > 1 and shared-rules.all(r => name not in r.over) {
      _guide("bounded-context.shared-data", "bounded context " + repr(id)
        + " lets " + shared.join(", ") + " write " + repr(name)
        + ", and no rule covers it. Expected: the rule every writer keeps, and "
        + "what holds it.")
    }
  }

  let inbound = flows.map(w => w.commands
    .map(c => (w.id, c.id, c.parties.filter(p => p in neighbor-ids)))
    .filter(m => m.at(2).len() > 0)).sum(default: ())
  let outbound = flows.map(w => w.sends
    .map(s => (w.id, s.id, s.parties.filter(p => p in neighbor-ids)))
    .filter(m => m.at(2).len() > 0)).sum(default: ())
  unit(
    id: id, title: title, overview: overview,
    interface: inbound.map(((flow, name, from)) => (
      [#raw(flow) takes #raw(name), from #from.join(", ")]
    )),
    invariants: shared-rules.map(r => r.rule),
    side-effects: outbound.map(((flow, name, to)) => (
      [#raw(flow) sends #raw(name) to #to.join(", ")]
    )),
    verification: verification, paths: paths,
    {
      [*Root partition.* #root]
      diagram(
        altitude: "L3", title: title, flow: flow,
        nodes: flows.map(w => (id: w.id, label: w.id, kind: "component"))
          + neighbors.map(n => (id: n.id, label: n.id,
            kind: n.at("kind", default: "external-system"))),
        edges: _bc-arrows(flows, neighbor-ids).map(((from, to, names)) => (
          from, to, names.join(", "))),
      )
      if neighbors.len() > 0 {
        md-table(2, ([Neighbor], [Role]) + neighbors.map(n => (
          n.id, [#n.role],
        )).flatten(), widths: (auto, 1fr))
      }
      if data.len() > 0 {
        // A reference is written with what the data holds. A column of its own
        // is mostly dashes, and it squeezes the names beside it together.
        md-table(5, (
          [Data], [Key], [Holds], [Written by], [Read by],
        ) + data.map(d => (
          d.id, [#d.key],
          {
            let refers = d.at("refers", default: ())
            if refers.len() == 0 [#d.holds] else [
              #d.holds. Refers to #refers.join(", ")
            ]
          },
          _bc-or-dash(writers(d.id)), _bc-or-dash(readers(d.id)),
        )).flatten(), widths: (auto, 2fr, 5fr, 2fr, 3fr))
      }
      if shared-rules.len() > 0 {
        md-table(3, ([Shared rule], [Over], [Held by])
          + shared-rules.map(r => (
            [#r.rule], r.over.join(", "), [#r.enforcement: #r.by],
          )).flatten())
      }
      body
      workflows.join()
    },
  )
}
