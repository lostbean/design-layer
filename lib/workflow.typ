// ---- the workflow: a unit whose behavior is declared as rules -------------
//
// A workflow takes one command at a time. It loads its state and the facts it
// needs, decides, saves the change, and asks for what has to happen next. Its
// author states the commands, the states, the rules, and the effects ONCE, as
// data, and everything a reader sees is derived from that: the unit's
// interface, its side effects, the drawn states, and the rules under each
// state. A hand-kept table beside a hand-kept drawing is two statements of one
// fact, and they drift.
//
// EVERY WORKFLOW HAS A KEY, and the key says how its instances stand to the
// root of the context: `at` the root, one instance for each; `under` it, one
// for each part of a root; or `apart` from any root, with an identity of its
// own. The key is data, so a bounded context can compare it with its root.
//
// IT IS A UNIT, not a block beside one. `workflow` checks its own data and
// then calls the unit, so its anchor, its folder contract, its nesting rules,
// and the `--unit` selector are the unit's. It draws that contract as a sheet
// (`sheet.typ`) rather than as the card.
//
// A WORKFLOW MAY HAVE NO STATES. Many decide a command from what they load
// and keep no lifecycle. Then `states` is an empty list, a rule names no
// `from` and no `to`, and nothing is drawn.
//
// GUARDS STAY OFF THE DRAWING. A guard is a phrase, and phrases on arcs force
// the solver to shrink the whole drawing until nothing on it can be read. The
// drawing names commands; the rules below it carry each guard.
#import "schema.typ": *
#import "tokens.typ": *
#import "rules.typ": *
#import "semantic.typ": *
#import "sheet.typ": *
#import "unit.typ": _unit-value, _unit-with

#let _wf-fail(id, msg, kind: "workflow") = _fail(kind, repr(id) + " " + msg)

#let _wf-name(value) = type(value) == str and value.trim() != ""
#let _wf-text(value) = _wf-name(value) or (
  type(value) == content and value != []
)

// Who is at the other end of a message: the ids of the parties, or none when
// the author wrote prose. A workflow alone accepts either; a bounded context
// needs ids, because only an id can be compared with the other end.
#let _wf-parties(value) = {
  if type(value) == str { return (value,) }
  if type(value) == array { return value }
  none
}
#let _wf-party-text(value) = if type(value) == array { value.join(", ") } else { value }
#let _wf-check-party(id, where, value) = {
  let named = type(value) == array and value.len() > 0 and value.all(_wf-name)
  if not named and not _wf-text(value) {
    _wf-fail(id, where + " is empty — name who is at the other end, as text "
      + "or as a list of ids")
  }
}

// Every list is an array, because `("one")` is a string in parentheses and
// would otherwise be walked character by character.
#let _wf-list(id, field, value, empty: true, kind: "workflow") = {
  let fail = _wf-fail.with(kind: kind)
  if value == none {
    fail(id, "is missing " + field + (if empty {
      " — write an empty list `()` when the honest answer is none"
    } else { "" }))
  }
  if type(value) != array {
    fail(id, field + " must be a list, got " + repr(value)
      + ". A one-item list needs its trailing comma")
  }
  if not empty and value.len() == 0 {
    fail(id, field + " is empty — at least one is declared")
  }
}

#let _wf-unique(id, field, names, kind: "workflow") = {
  let fail = _wf-fail.with(kind: kind)
  for (i, name) in names.enumerate() {
    if not _wf-name(name) {
      fail(id, field + " holds " + repr(name) + ", which is not a name")
    }
    if name in names.slice(0, i) {
      fail(id, field + " declares " + repr(name) + " twice")
    }
  }
}

// A record names exactly the keys it may carry, so a misspelled `when` is
// refused rather than read as a rule that always applies.
#let _wf-record(id, where, value, required, optional: (), kind: "workflow") = {
  let fail = _wf-fail.with(kind: kind)
  if type(value) != dictionary {
    fail(id, where + " must be a record with " + required.join(", ")
      + ", got " + repr(value))
  }
  for key in required {
    if key not in value { fail(id, where + " is missing " + key) }
  }
  for (key, item) in value {
    if key not in required + optional {
      fail(id, where + " has unknown key " + repr(key) + " — expected "
        + (required + optional).join(", "))
    }
  }
}

#let _wf-declared(id, where, noun, name, names) = {
  if name not in names {
    _wf-fail(id, where + " names undeclared " + noun + " " + repr(name)
      + ". Declared: " + names.map(repr).join(", ", default: "none"))
  }
}

// One shape for every rule, whatever the author left out: `from` and `react`
// are lists, and an absent key is none.
#let _wf-rules(id, rules, commands, states, ends, effects) = {
  let stateful = states.len() > 0
  rules.enumerate().map(((i, rule)) => {
    let where = "rules[" + str(i) + "]"
    _wf-record(id, where, rule,
      if stateful { ("from", "on", "to") } else { ("on",) },
      optional: ("when", "change", "react"))
    let from = rule.at("from", default: ())
    if type(from) != array { from = (from,) }
    if stateful and from.len() == 0 {
      _wf-fail(id, where + " leaves no state — from is empty")
    }
    _wf-unique(id, where + ".from", from)
    _wf-declared(id, where, "command", rule.on, commands)
    for state in from {
      _wf-declared(id, where, "state", state, states)
      if state in ends {
        _wf-fail(id, where + " leaves " + repr(state)
          + ", which is declared as an end")
      }
    }
    if stateful { _wf-declared(id, where, "state", rule.to, states) }
    for key in ("when", "change") {
      if key in rule and not _wf-text(rule.at(key)) {
        _wf-fail(id, where + "." + key + " is empty or not text — leave the "
          + "key out when there is nothing to state")
      }
    }
    let asked = rule.at("react", default: ())
    _wf-list(id, where + ".react", asked)
    _wf-unique(id, where + ".react", asked)
    for name in asked { _wf-declared(id, where, "effect", name, effects) }
    (
      from: from, on: rule.on, when: rule.at("when", default: none),
      change: rule.at("change", default: none),
      to: rule.at("to", default: none), react: asked,
    )
  })
}

// TWO RULES FOR ONE STATE AND COMMAND must each say when they apply, and must
// not say the same thing. Whether two different guards exclude each other is
// prose, and no check here claims to decide it.
#let _wf-unambiguous(id, rules) = {
  for (i, a) in rules.enumerate() {
    for b in rules.slice(i + 1) {
      if a.on != b.on { continue }
      let shared = a.from.filter(s => s in b.from)
      if a.from.len() > 0 and shared.len() == 0 { continue }
      let at = if shared.len() == 0 { "" } else {
        " in state " + repr(shared.first())
      }
      if a.when == none or b.when == none or a.when == b.when {
        _wf-fail(id, "has two rules for command " + repr(a.on) + at
          + " that nothing tells apart — give each its own when")
      }
    }
  }
}

#let _wf-check-machine(id, states, initial, ends, rules) = {
  if states.len() == 0 {
    if initial != none or ends.len() > 0 {
      _wf-fail(id, "declares no states, so it has no initial and no ends")
    }
    return
  }
  if initial == none { _wf-fail(id, "is missing initial — name the first state") }
  _wf-declared(id, "initial", "state", initial, states)
  for state in ends { _wf-declared(id, "ends", "state", state, states) }
  let reached = (initial,)
  for _ in states {
    for rule in rules {
      if rule.to not in reached and rule.from.any(s => s in reached) {
        reached.push(rule.to)
      }
    }
  }
  for state in states {
    if state not in reached {
      _wf-fail(id, "never reaches state " + repr(state) + " from "
        + repr(initial))
    }
    if state not in ends and rules.all(r => state not in r.from) {
      _wf-fail(id, "has no rule that leaves state " + repr(state)
        + " — add the rule, or declare the state in ends")
    }
  }
}

// One arc per pair of states, naming every command that takes it.
#let _wf-arcs(rules) = {
  let arcs = (:)
  for rule in rules {
    for state in rule.from {
      if state == rule.to { continue }
      let key = repr((state, rule.to))
      let arc = arcs.at(key, default: (state, rule.to, ()))
      if rule.on not in arc.at(2) { arc.at(2).push(rule.on) }
      arcs.insert(key, arc)
    }
  }
  arcs.values().map(((from, to, on)) => (from, to, on.join("\n")))
}

// ---- the key ------------------------------------------------------------

#let _WF-KEYS = ("at", "under", "apart")

// (kind, parts): `parts` is the root, the root and each part under it, or the
// workflow's own identity.
#let _wf-key(id, key) = {
  let expected = ("write (at: \"root\"), (under: (\"root\", \"part\")), or "
    + "(apart: \"identity\")")
  if key == none {
    _wf-fail(id, "is missing key — " + expected)
  }
  if type(key) != dictionary or key.len() != 1 or key.keys().first() not in _WF-KEYS {
    _wf-fail(id, "has key " + repr(key) + " — " + expected)
  }
  let (kind, value) = key.pairs().first()
  if kind == "under" {
    if type(value) != array or value.len() < 2 {
      _wf-fail(id, "is keyed under a root, so its key names the root and at "
        + "least one part — " + expected)
    }
    _wf-unique(id, "key", value)
    return (kind: kind, parts: value)
  }
  if not _wf-name(value) {
    _wf-fail(id, "has key " + repr(key) + " — " + expected)
  }
  (kind: kind, parts: (value,))
}

#let _wf-key-means(key) = (
  "one instance per " + key.parts.join(" and ")
    + if key.kind == "apart" { ", no root" } else { "" }
)
#let _wf-key-shown(key) = [#key.kind #strong(key.parts.join(" / "))]

// ---- the effects --------------------------------------------------------

// What a workflow may ask for once a change is saved, by the word that asks:
//   send      a command, to a workflow of the same context
//   arm       a deadline, which sends a command once it is due: to the workflow
//             itself, or to another one of the context when `to` names it. It
//             may send one of several, and which one is said by a list
//   publish   a message, to an outlet outside the context
//   announce  an event, to whoever listens
#let _WF-EFFECTS = (
  send: ("to",), arm: ("command", "due"), publish: ("to",), announce: ("key",),
)

#let _WF-EFFECT-OPTIONS = (arm: ("to",))

#let _wf-effect(id, where, value) = {
  let kinds = if type(value) == dictionary {
    value.keys().filter(k => k in _WF-EFFECTS)
  } else { () }
  if kinds.len() != 1 {
    _wf-fail(id, where + " must be one of (send, to), (arm, command, due), "
      + "(publish, to), or (announce, key), got " + repr(value))
  }
  let kind = kinds.first()
  _wf-record(id, where, value, (kind,) + _WF-EFFECTS.at(kind),
    optional: _WF-EFFECT-OPTIONS.at(kind, default: ()))
  for field in ("due", "key") {
    if field in value and not _wf-text(value.at(field)) {
      _wf-fail(id, where + "." + field + " is empty")
    }
  }
  if "to" in value { _wf-check-party(id, where + ".to", value.to) }
  // A deadline is one thing that is pending, so it has one receiver.
  if kind == "arm" and "to" in value and not _wf-name(value.to) {
    _wf-fail(id, where + ".to must name one workflow, got " + repr(value.to))
  }
  let commands = ()
  if kind == "arm" {
    commands = if type(value.command) == array { value.command } else { (value.command,) }
    _wf-list(id, where + ".command", commands, empty: false)
    _wf-unique(id, where + ".command", commands)
  }
  (
    kind: kind, id: value.at(kind), commands: commands,
    to: value.at("to", default: if kind == "arm" { id }),
    note: value.at("due", default: value.at("key", default: none)),
  )
}

// A deadline of a workflow for itself stays inside it. One for another workflow
// leaves it, as a send does, only later.
#let _wf-own-deadline(id, e) = e.kind == "arm" and e.to == id

#let _wf-armed(e) = e.commands.map(c => _sheet-id(c)).join(_sheet-quiet[ or ])

#let _wf-effect-text(id, e) = {
  let name = raw(e.id)
  if e.kind == "send" [Sends #name to #_wf-party-text(e.to)]
  else if e.kind == "arm" [Arms the deadline #name, which sends #e.commands.map(raw).join([ or ])#if e.to != id [ to #e.to]: #e.note]
  else if e.kind == "publish" [Publishes #name to #_wf-party-text(e.to)]
  else [Announces the event #name, keyed by #e.note]
}

// What stands beside an effect that leaves, on a sheet.
#let _wf-effect-note(e) = {
  if e.kind == "announce" [by #e.note]
  else if e.kind == "arm" [sends #_wf-armed(e) to #e.to \ #_sheet-quiet(e.note)]
  else [to #_wf-party-text(e.to)]
}

// ---- the page -----------------------------------------------------------

// Rules that start in the same states, under those states. Within a band the
// rules of one command stand together and name it once.
#let _wf-rule-groups(rules) = {
  let groups = (:)
  for rule in rules {
    let key = repr(rule.from)
    let group = groups.at(key, default: (from: rule.from, rules: ()))
    group.rules.push(rule)
    groups.insert(key, group)
  }
  groups.values().map(group => {
    let commands = group.rules.map(r => r.on).dedup()
    (from: group.from, rules: commands.map(c => (
      group.rules.filter(r => r.on == c)
    )).join())
  })
}

#let _wf-rules-drawn(states, rules) = {
  set par(justify: false)
  set text(size: RENDERER-BODY)
  let stateful = states.len() > 0
  let asking = rules.any(r => r.react.len() > 0)
  let row(command, body, to, react) = (
    (command, body) + if stateful { (to,) } + if asking { (react,) }
  )
  let columns = row(3.2cm, 1fr, 2.8cm, 3.1cm)
  let table(cells) = grid(columns: columns, ..cells)
  block(below: 0.7pt, sticky: true, table(row(
    [Command], [When, and what changes], [Next state], [Asks for],
  ).map(h => grid.cell(
    inset: (y: 4.5pt), stroke: (bottom: 0.7pt + MUTED), _sheet-label(h),
  ))))
  for group in _wf-rule-groups(rules) {
    if stateful {
      block(
        width: 100%, above: 0pt, below: 0pt, sticky: true,
        fill: _STATE.lighten(94%), inset: (x: 5pt, y: 5.5pt),
        [In #group.from.map(_sheet-state).join([ or ])],
      )
    }
    let last = none
    let cells = ()
    for r in group.rules {
      let first = r.on != last
      last = r.on
      cells += row(
        if first { _sheet-id(r.on) },
        {
          if r.when == none { _sheet-quiet[always] } else { r.when }
          if r.change != none [ \ #_sheet-quiet[saves] #r.change]
        },
        if stateful {
          if r.from == (r.to,) { _sheet-quiet[stays] } else { _sheet-state(r.to) }
        },
        if r.react.len() > 0 { _sheet-ids(r.react) },
      ).map(cell => grid.cell(
        inset: (y: 4.5pt, right: _GAP), breakable: false,
        stroke: (top: if first { 0.35pt + HAIRLINE } else { none }), cell,
      ))
    }
    block(above: 0pt, below: 0pt, table(cells))
  }
  line(length: 100%, stroke: 0.35pt + HAIRLINE)
}

#let _wf-sheet(id, key, overview, commands, states, initial, ends, rules,
  refusals, facts, saves, effects, invariants, verification, flow) = paths => {
  let timed = effects.filter(e => _wf-own-deadline(id, e))
  let kept(label, body) = (_sheet-label(label), body)
  _sheet-masthead("workflow",
    [#_wf-key-shown(key) #_sheet-quiet[· #_wf-key-means(key)]], id, overview)
  _sheet-crossing(([Commands], [Loads and saves], [Asks for]), ((
    _sheet-in(commands.filter(c => (
      timed.all(e => c.id not in e.commands) or _wf-parties(c.from) != (id,)
    )).map(c => (c.id, {
      [from #_wf-party-text(c.from)]
      if "answer" in c [ \ answers #c.answer]
    }))),
    grid(
      columns: (auto, 1fr), column-gutter: 9pt, row-gutter: 6pt,
      ..kept([State], if saves.len() == 0 { _sheet-quiet[none] } else { _sheet-ids(saves) }),
      ..kept([Facts], if facts.len() == 0 { _sheet-quiet[none] } else { _sheet-ids(facts) }),
      ..timed.map(e => kept([Deadline],
        [#e.id #_sheet-quiet[sends] #_wf-armed(e) \ #_sheet-quiet(e.note)],
      )).join(),
    ),
    // What stays in the context and what leaves it are told apart by the word.
    if effects.len() == timed.len() {
      pad(left: 17pt, _sheet-quiet[nothing])
    } else { _sheet-out((
      ("send", [Sends]), ("arm", [Sends when due]), ("publish", [Publishes, outside]), ("announce", [Announces]),
    ).map(((kind, label)) => {
      let of-kind = effects.filter(e => e.kind == kind and e not in timed)
      if of-kind.len() == 0 { () } else {
        (label,) + of-kind.map(e => (e.id, _wf-effect-note(e)))
      }
    }).join()) },
  ),))
  if states.len() > 0 {
    _sheet-part([States], _sheet-states(states, initial, ends, _wf-arcs(rules), flow))
  }
  _sheet-part([Rules], _wf-rules-drawn(states, rules))
  _sheet-part([Refusals], if refusals.len() == 0 {
    _sheet-quiet[None: every command is accepted.]
  } else {
    block(below: 4pt, sticky: true, text(size: RENDERER-BODY,
      _sheet-quiet[A command that no rule takes changes nothing and is refused.]))
    _sheet-table((3.2cm, 1fr), (), refusals.map(r => (_sheet-id(r.id), r.when)))
  })
  _sheet-closing(invariants, verification, paths)
}

#let workflow(
  id: none, title: none, overview: none, key: none,
  commands: none, states: none, initial: none, ends: (), rules: none,
  refusals: none, facts: none, saves: none, effects: none,
  invariants: none, verification: none, paths: none,
  flow: auto, ..rest,
) = {
  if not _wf-name(id) {
    _fail("workflow", "is missing id — a workflow is a unit, and its anchor "
      + "and its folder contract resolve against the id")
  }
  for (name, _) in rest.named() {
    _wf-fail(id, "has unknown attribute " + name + "= — a workflow derives "
      + "interface and side-effects from commands, saves, and effects")
  }
  if rest.pos().len() > 1 {
    _wf-fail(id, "takes one optional body")
  }
  if flow not in (auto, "left-to-right", "top-to-bottom") {
    _wf-fail(id, "has flow " + repr(flow)
      + " — expected auto, \"left-to-right\", or \"top-to-bottom\"")
  }
  let key = _wf-key(id, key)
  _wf-list(id, "commands", commands, empty: false)
  _wf-list(id, "states", states)
  _wf-list(id, "ends", ends)
  _wf-list(id, "rules", rules, empty: false)
  _wf-list(id, "refusals", refusals)
  _wf-list(id, "facts", facts)
  _wf-list(id, "saves", saves)
  _wf-list(id, "effects", effects)
  for (i, c) in commands.enumerate() {
    let where = "commands[" + str(i) + "]"
    _wf-record(id, where, c, ("id", "from"), optional: ("answer",))
    _wf-check-party(id, where + ".from", c.from)
    if "answer" in c and not _wf-text(c.answer) {
      _wf-fail(id, where + ".answer is empty — leave the key out when the "
        + "command is only accepted")
    }
  }
  for (i, r) in refusals.enumerate() {
    let where = "refusals[" + str(i) + "]"
    _wf-record(id, where, r, ("id", "when"))
    if not _wf-text(r.when) { _wf-fail(id, where + ".when is empty") }
  }
  let effects = effects.enumerate().map(((i, e)) => (
    _wf-effect(id, "effects[" + str(i) + "]", e)
  ))
  let command-ids = commands.map(c => c.id)
  let effect-ids = effects.map(e => e.id)
  _wf-unique(id, "commands", command-ids)
  _wf-unique(id, "states", states)
  _wf-unique(id, "ends", ends)
  _wf-unique(id, "refusals", refusals.map(r => r.id))
  _wf-unique(id, "facts", facts)
  _wf-unique(id, "saves", saves)
  _wf-unique(id, "effects", effect-ids)
  // A fact is what a workflow may only read. One it also saves is its state.
  for name in facts {
    if name in saves {
      _wf-fail(id, "names " + repr(name) + " in facts and in saves — a fact "
        + "is only loaded, and what a workflow saves is its own state")
    }
  }
  // What another workflow takes is that workflow's to state. A bounded context
  // compares the two.
  for e in effects.filter(e => _wf-own-deadline(id, e)) {
    for name in e.commands {
      _wf-declared(id, "deadline " + repr(e.id), "command", name, command-ids)
      let from = _wf-parties(commands.find(c => c.id == name).from)
      if from == none or id not in from {
        _wf-fail(id, "arms deadline " + repr(e.id) + ", and command "
          + repr(name) + " does not name " + repr(id) + " in from")
      }
    }
  }
  let rules = _wf-rules(id, rules, command-ids, states, ends, effect-ids)
  for name in command-ids {
    if rules.all(r => r.on != name) {
      _wf-fail(id, "has no rule for command " + repr(name))
    }
  }
  for name in effect-ids {
    if rules.all(r => name not in r.react) {
      _wf-fail(id, "declares effect " + repr(name) + ", and no rule asks for it")
    }
  }
  _wf-unambiguous(id, rules)
  _wf-check-machine(id, states, initial, ends, rules)
  // No refusals is a claim: every command has a rule in every state.
  if refusals.len() == 0 {
    for state in states {
      for name in command-ids {
        if rules.all(r => r.on != name or state not in r.from) {
          _wf-fail(id, "declares no refusals, and no rule takes command "
            + repr(name) + " in state " + repr(state))
        }
      }
    }
  }

  // What a bounded context compares, and what it draws of each workflow. It
  // draws nothing itself, and both readers of the projection pass over it.
  let mark = [#metadata((design-workflow: (
    id: id, title: title, overview: overview, key: key,
    facts: facts, saves: saves,
    commands: commands.map(c => (id: c.id, parties: _wf-parties(c.from))),
    effects: effects.map(e => e + (
      parties: if e.to == none { () } else {
        _wf-parties(e.to)
      },
    )),
  )))<design-workflow>]
  let model = if context-projection {
    semantic("workflow", fields: (
      key: [#key.kind #key.parts.join(" / ") (#_wf-key-means(key))],
      facts: facts, states: states, initial: initial, ends: ends,
      rules: rules, refusals: refusals,
    ))
  }
  // The break keeps an authored body from joining the model's last line.
  let body = model + for body in rest.pos() { parbreak() + body }
  mark + _unit-with(
    _wf-sheet(id, key, overview, commands, states, initial, ends, rules,
      refusals, facts, saves, effects, invariants, verification, flow),
    id: id, title: title, overview: overview,
    interface: commands.map(c => [#raw(c.id), from #_wf-party-text(c.from)#if "answer" in c [; answers #c.answer]]),
    invariants: invariants,
    side-effects: (
      saves.map(name => [Saves #raw(name)]) + effects.map(e => _wf-effect-text(id, e))
    ),
    verification: verification, paths: paths,
    ..if body != none { (body,) },
  )
}
