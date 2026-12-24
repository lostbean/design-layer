// ---- the workflow: a unit whose behavior is declared as rules -------------
//
// A workflow decides one command at a time. Its author states the commands,
// the states, and the rules between them ONCE, as data, and everything a
// reader sees is derived from that: the unit's interface, its side effects,
// the drawn state machine, and the rule table. A hand-kept table beside a
// hand-kept machine is two statements of one fact, and they drift.
//
// IT IS A UNIT, not a block beside one. `workflow` checks its own data and
// then calls `unit`, so its anchor, its folder contract, its nesting rules,
// and the `--unit` selector are the unit's. What this file adds to the unit's
// body is one model: the partition, the reads, the machine, and the rules.
//
// A WORKFLOW MAY HAVE NO STATES. Many decide a command from what they read
// and keep no lifecycle. Then `states` is an empty list, a rule names no
// `from` and no `to`, and no machine is drawn.
//
// GUARDS STAY OFF THE DRAWING. A guard is a phrase, and phrases on arcs force
// the solver to shrink the whole machine until nothing on it can be read. The
// drawing names commands; the table beside it carries each guard.
#import "schema.typ": *
#import "tokens.typ": *
#import "rules.typ": *
#import "semantic.typ": *
#import "visuals.typ": md-table
#import "machine.typ": state-machine
#import "unit.typ": unit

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

// One shape for every rule, whatever the author left out: `from` and `sends`
// are lists, and an absent key is none.
#let _wf-rules(id, rules, commands, states, ends, sends) = {
  let stateful = states.len() > 0
  rules.enumerate().map(((i, rule)) => {
    let where = "rules[" + str(i) + "]"
    _wf-record(id, where, rule,
      if stateful { ("from", "on", "to") } else { ("on",) },
      optional: ("when", "change", "sends"))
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
    let sent = rule.at("sends", default: ())
    _wf-list(id, where + ".sends", sent)
    _wf-unique(id, where + ".sends", sent)
    for name in sent { _wf-declared(id, where, "send", name, sends) }
    (
      from: from, on: rule.on, when: rule.at("when", default: none),
      change: rule.at("change", default: none),
      to: rule.at("to", default: none), sends: sent,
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
      let key = repr((state, rule.to))
      let arc = arcs.at(key, default: (state, rule.to, ()))
      if rule.on not in arc.at(2) { arc.at(2).push(rule.on) }
      arcs.insert(key, arc)
    }
  }
  arcs.values().map(((from, to, on)) => (from, to, on.join("\n")))
}

#let _wf-names(names) = names.map(n => raw(n)).join(", ", default: [none])

#let _wf-table(states, rules) = {
  // A column no rule fills is left out, so an empty one never suggests that
  // something was forgotten.
  let guarded = rules.any(r => r.when != none)
  let changing = rules.any(r => r.change != none)
  let sending = rules.any(r => r.sends.len() > 0)
  let row(from, on, when, change, to, sends) = (
    if states.len() > 0 { (from,) } + (on,)
    + if guarded { (when,) } + if changing { (change,) }
    + if states.len() > 0 { (to,) } + if sending { (sends,) }
  )
  let head = row([From], [Command], [When], [Change], [To], [Sends])
  let cells = rules.map(r => row(
    r.from.join(", "), r.on,
    if r.when == none { [always] } else { [#r.when] },
    if r.change == none { [—] } else { [#r.change] },
    r.to,
    if r.sends.len() == 0 { [—] } else { r.sends.join(", ") },
  ))
  md-table(head.len(), head + cells.flatten(),
    widths: row(auto, auto, 4fr, 3fr, auto, 3fr))
}

#let workflow(
  id: none, title: none, overview: none, partition: none,
  commands: none, states: none, initial: none, ends: (), rules: none,
  otherwise: none, reads: none, writes: none, sends: none,
  invariants: none, verification: none, paths: none,
  flow: "left-to-right", ..rest,
) = {
  if not _wf-name(id) {
    _fail("workflow", "is missing id — a workflow is a unit, and its anchor "
      + "and its folder contract resolve against the id")
  }
  for (name, _) in rest.named() {
    _wf-fail(id, "has unknown attribute " + name + "= — a workflow derives "
      + "interface and side-effects from commands, writes, and sends")
  }
  if rest.pos().len() > 1 {
    _wf-fail(id, "takes one optional body")
  }
  if not _wf-text(partition) {
    _wf-fail(id, "is missing partition — state what one instance is keyed by")
  }
  if not _wf-text(otherwise) {
    _wf-fail(id, "is missing otherwise — state what happens to a command that "
      + "no rule takes")
  }
  _wf-list(id, "commands", commands, empty: false)
  _wf-list(id, "states", states)
  _wf-list(id, "ends", ends)
  _wf-list(id, "rules", rules, empty: false)
  _wf-list(id, "reads", reads)
  _wf-list(id, "writes", writes)
  _wf-list(id, "sends", sends)
  for (i, c) in commands.enumerate() {
    let where = "commands[" + str(i) + "]"
    _wf-record(id, where, c, ("id", "sender"))
    _wf-check-party(id, where + ".sender", c.sender)
  }
  for (i, s) in sends.enumerate() {
    let where = "sends[" + str(i) + "]"
    _wf-record(id, where, s, ("id", "to"))
    _wf-check-party(id, where + ".to", s.to)
  }
  let command-ids = commands.map(c => c.id)
  let send-ids = sends.map(s => s.id)
  _wf-unique(id, "commands", command-ids)
  _wf-unique(id, "states", states)
  _wf-unique(id, "ends", ends)
  _wf-unique(id, "reads", reads)
  _wf-unique(id, "writes", writes)
  _wf-unique(id, "sends", send-ids)
  let rules = _wf-rules(id, rules, command-ids, states, ends, send-ids)
  for name in command-ids {
    if rules.all(r => r.on != name) {
      _wf-fail(id, "has no rule for command " + repr(name))
    }
  }
  for name in send-ids {
    if rules.all(r => name not in r.sends) {
      _wf-fail(id, "declares send " + repr(name) + ", and no rule sends it")
    }
  }
  _wf-unambiguous(id, rules)
  _wf-check-machine(id, states, initial, ends, rules)

  let model = if context-projection {
    semantic("workflow", fields: (
      partition: partition, reads: reads, states: states, initial: initial,
      ends: ends, rules: rules, otherwise: otherwise,
    ))
  } else [
    *Partition.* #partition

    *Reads.* #_wf-names(reads)

    #if states.len() > 0 {
      state-machine(title: title, flow: flow, states: states,
        initial: initial, accepting: ends, transitions: _wf-arcs(rules))
    }
    #_wf-table(states, rules)

    *Otherwise.* #otherwise
  ]
  // What a bounded context compares, as plain ids. It draws nothing, and both
  // readers of the projection pass over it.
  let mark = [#metadata((design-workflow: (
    id: id, reads: reads, writes: writes,
    commands: commands.map(c => (id: c.id, parties: _wf-parties(c.sender))),
    sends: sends.map(s => (id: s.id, parties: _wf-parties(s.to))),
  )))<design-workflow>]
  mark + unit(
    id: id, title: title, overview: overview,
    interface: commands.map(c => [#raw(c.id), from #_wf-party-text(c.sender)]),
    invariants: invariants,
    side-effects: (
      writes.map(w => [Writes #raw(w)])
      + sends.map(s => [Sends #raw(s.id) to #_wf-party-text(s.to)])
    ),
    verification: verification, paths: paths,
    // The break keeps an authored body from joining the model's last line.
    model + for body in rest.pos() { parbreak() + body },
  )
}
