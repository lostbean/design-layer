// ---- the sheet: how a context and a workflow are both drawn --------------
//
// A context and a workflow are the same kind of thing at two depths: a
// boundary, what comes in across it, and what goes out. So they share one
// anatomy, and POSITION CARRIES THE MEANING. The left column is what arrives,
// the tinted middle is what stays inside, the right column is what leaves. A
// name in an outer column has crossed the boundary, and no name crosses it
// without standing there.
//
// Below that, both sheets are read through BANDS: a context groups its
// workflows by their key, a workflow groups its rules by the state they start
// in. A state name is always the same amber chip, in a band, at the end of a
// rule, and in the drawing.
//
// Nothing here validates. `workflow.typ` and `bounded-context.typ` check what
// they are given and then call this file to draw it.
#import "schema.typ": *
#import "tokens.typ": *
#import "packages.typ": *
#import "native.typ": _pill

#let _INSIDE = TINT-COLOR.at("teal")
#let _STATE = TINT-COLOR.at("amber")
#let _OUTER = 4.75cm
#let _GAP = 9pt

#let _sheet-id(name, fill: INK) = text(
  font: "DejaVu Sans Mono", size: 7.1pt, fill: fill, name,
)
#let _sheet-ids(names) = names.map(n => box(_sheet-id(n))).join(", ")
#let _sheet-quiet(body) = text(fill: MUTED, body)
#let _sheet-label(body) = text(
  size: RENDERER-COMPACT, weight: "bold", fill: MUTED, body,
)

// A part of a sheet: its name, then its content. The name never ends a page.
#let _sheet-part(name, body) = {
  block(above: 15pt, below: 8pt, sticky: true, text(
    size: RENDERER-TITLE, weight: "semibold", fill: INK, name,
  ))
  body
}

// The line under a sheet's heading: what kind of thing it is, how it is keyed,
// and the id everything else cites it by.
#let _sheet-masthead(role, key, id, overview) = {
  set par(justify: false)
  block(width: 100%, above: 9pt, below: 8pt, sticky: true, grid(
    columns: (1fr, auto), align: (left + horizon, right + horizon),
    [#_pill(role, _INSIDE) #h(4pt) #text(size: RENDERER-BODY, key)],
    _sheet-id(id, fill: MUTED),
  ))
  block(width: 88%, above: 0pt, below: 12pt, sticky: true, overview)
}

// ---- crossing the boundary ----------------------------------------------

#let _sheet-arrow = box(width: 13pt, height: 5pt, baseline: 0pt, {
  place(left + horizon, line(length: 10pt, stroke: 0.7pt + _INSIDE))
  place(right + horizon, polygon(
    fill: _INSIDE, (0pt, 0pt), (4.5pt, 2.25pt), (0pt, 4.5pt),
  ))
})

#let _sheet-message(name, party) = [#box(_sheet-id(name)) #_sheet-quiet(party)]

#let _sheet-in(messages) = stack(spacing: 6.5pt, ..messages.map(m => grid(
  columns: (1fr, 13pt), column-gutter: 4pt, align: (right, right + horizon),
  _sheet-message(..m), _sheet-arrow,
)))
// A message that leaves is a (name, party) pair; a bare content names the kind
// of the messages under it.
#let _sheet-out(messages) = stack(spacing: 6.5pt, ..messages.map(m => grid(
  columns: (13pt, 1fr), column-gutter: 4pt, align: (left + horizon, left),
  ..if type(m) == content { ([], _sheet-label(m)) } else {
    (_sheet-arrow, _sheet-message(..m))
  },
)))

// `rows` are (in, inside, out) triples, or a band: one content, for the middle.
#let _sheet-crossing(head, rows) = {
  set par(justify: false)
  set text(size: RENDERER-BODY)
  let wall = 0.9pt + _INSIDE
  let middle(body, fill, top: none) = grid.cell(
    fill: fill, inset: (x: 9pt, y: 6pt), breakable: false,
    stroke: (left: wall, right: wall, top: top), body,
  )
  let outer(body, side) = grid.cell(
    inset: if side == left { (right: 0pt, y: 6pt) } else { (left: 0pt, y: 6pt) },
    breakable: false, body,
  )
  let cells = ()
  let after-band = true
  for row in rows {
    if type(row) == content {
      cells += (outer([], left), middle(row, _INSIDE.lighten(86%)), outer([], right))
      after-band = true
    } else {
      cells += (
        outer(row.at(0), left),
        middle(row.at(1), _INSIDE.lighten(96%),
          top: if after-band { none } else { 0.4pt + _INSIDE.lighten(60%) }),
        outer(row.at(2), right),
      )
      after-band = false
    }
  }
  grid(
    columns: (_OUTER, 1fr, _OUTER),
    grid.header(
      grid.cell(align: right, inset: (right: 17pt, bottom: 5pt), _sheet-label(head.at(0))),
      grid.cell(inset: (x: 9pt, bottom: 5pt), stroke: (bottom: wall), _sheet-label(head.at(1))),
      grid.cell(inset: (left: 17pt, bottom: 5pt), _sheet-label(head.at(2))),
    ),
    ..cells,
    grid.footer(repeat: false, [], grid.cell(stroke: (top: wall), []), []),
  )
}

// ---- open tables and bands ----------------------------------------------

#let _sheet-table(columns, head, rows) = {
  set par(justify: false)
  set text(size: RENDERER-BODY)
  let last = columns.len() - 1
  let cell(i, body, ..args) = grid.cell(
    ..args, inset: (y: 4.5pt, right: if calc.rem(i, last + 1) == last { 0pt } else { _GAP }),
    breakable: false, body,
  )
  grid(
    columns: columns,
    ..if head.len() > 0 { (grid.header(..head.enumerate().map(((i, h)) => cell(
      i, _sheet-label(h), stroke: (bottom: 0.7pt + MUTED),
    ))),) },
    ..rows.flatten().enumerate().map(((i, body)) => cell(
      i, body, stroke: (bottom: 0.35pt + HAIRLINE),
    )),
  )
}

// What a unit's contract still owes the page once the sheet has said the rest.
#let _sheet-closing(invariants, verification, paths) = {
  set text(size: RENDERER-BODY)
  if type(invariants) == array and invariants.len() > 0 {
    _sheet-part([Always true], list(tight: true, ..invariants))
  }
  block(width: 100%, breakable: false, above: 13pt, below: 12pt, {
    set par(justify: false)
    grid(
      columns: (auto, 1fr, auto, auto), column-gutter: 8pt,
      stroke: none, align: left,
      _sheet-label([Verified by]), verification, _sheet-label([Code]), paths,
    )
  })
}

#let _sheet-state(name) = box(
  fill: _STATE.lighten(88%), stroke: 0.5pt + _STATE.lighten(45%),
  inset: (x: 4pt), outset: (y: 2.2pt), radius: 2pt,
  text(size: RENDERER-COMPACT, fill: _STATE.darken(22%), weight: "semibold", name),
)

// ---- drawings a solver lays out -----------------------------------------

#let _sheet-quote(s) = {
  "\"" + str(s).replace("\\", "\\\\").replace("\"", "\\\"") + "\""
}

// `source` takes a rank direction. `flow` is auto: whichever direction needs
// less shrinking. A drawing is never stretched past its natural size.
#let _sheet-solved(source, flow: auto, labels: (:), clusters: (:)) = layout(size => {
  let draw(src, ..args) = dot-render(
    src, math-mode: "text", labels: labels, clusters: clusters, ..args,
  )
  let fit(rank) = {
    let src = source(rank)
    let natural = measure(draw(src))
    (src: src, width: natural.width, scale: calc.min(
      1, size.width / natural.width, 15cm / natural.height,
    ))
  }
  let best = if flow == "top-to-bottom" { fit("TB") } else { fit("LR") }
  if flow == auto and best.scale < 0.95 {
    let other = fit("TB")
    if other.scale > best.scale { best = other }
  }
  block(width: 100%, breakable: false, align(center,
    draw(best.src, width: best.width * best.scale),
  ))
})

// THE STATES. Boxes and not circles: a circle grows with the square of its
// name, and a workflow's states have names. A rule that stays where it is is
// written in the rules and not drawn, because a loop says nothing about where
// a workflow can go.
#let _sheet-states(states, initial, ends, arcs, flow) = {
  let quote = _sheet-quote
  let ink = quote(_STATE.to-hex())
  _sheet-solved(flow: flow, rank => (
    "digraph {\n rankdir=" + rank + ";\n"
    + " graph [nodesep=0.14, ranksep=0.34];\n"
    + " node [shape=box, style=\"rounded,filled\", fontname=\"Libertinus Serif\","
    + " fontsize=9, height=0.27, width=0.4, margin=\"0.09,0.03\", color=" + ink
    + ", fillcolor=" + quote(_STATE.lighten(88%).to-hex()) + ", penwidth=0.8];\n"
    + " edge [fontname=\"Libertinus Serif\", fontsize=8.5, arrowsize=0.55,"
    + " penwidth=0.7, color=" + quote(MUTED.to-hex())
    + ", fontcolor=" + quote(INK.to-hex()) + "];\n"
    + " __entry [shape=point, width=0.07, color=" + ink + "];\n"
    + " __entry -> " + quote(initial) + ";\n"
    + ends.map(s => " " + quote(s) + " [peripheries=2];\n").join(default: "")
    + arcs.map(((from, to, on)) => " " + quote(from) + " -> " + quote(to)
      + " [label=" + quote(on) + "];\n").join(default: "")
    + states.map(s => " " + quote(s) + ";\n").join(default: "") + "}"
  ))
}

// THE DATA AND HOW IT JOINS. Each end of a line carries the usual relational
// mark for how many rows stand there, and the marks a drawing uses are named
// under it, so nobody has to know them already. A solid line is a foreign key.
// A dashed one is a join that only queries make, and nothing in the database
// keeps it true.
//
// THE STRONG BORDER IS THE CONTEXT, and everything drawn is inside it: a table
// with no root in its key belongs to the context as much as the others do. The
// pale ground inside it holds the data whose key begins with the root. It has no
// outline, because a second border reads as a second owner. What stands beside
// it is only said not to be keyed by the root. Whether a row of it still belongs
// to one root is not in the key, so the drawing does not claim either.
//
// A line runs from the data referred to, so what others depend on comes first.
// Drawn downward, lines from data apart then enter the ground at its top, where
// they would cross its label, so the label moves to the bottom.
//
// THE NAMES JOINED STAND ON THEIR LINE, as a part the solver places like a
// table. As labels of a line they are placed after the lines are, and where
// tables refer to each other they landed on one another. `newrank` ranks the
// keyed data and the rest together. Without it each group is ranked alone, two
// tables that join end up in one rank, and their line leaves the border.
//
// THE DATA BESIDE THE GROUND HAS NO FRAME, not even a hidden one to hold its
// name. A frame keeps its tables together, away from those they join, and the
// lines then cross many times over. The legend names that data instead.
#let _SHEET-ENDS = (
  "1": ("teetee", "exactly one"),
  "0..1": ("teeodot", "one or none"),
  "n": ("crowtee", "one or more"),
  "0..n": ("crowodot", "any number"),
)

#let _sheet-end-mark(end) = {
  let pen = 0.8pt + MUTED
  let many = end in ("n", "0..n")
  box(width: 22pt, height: 7pt, baseline: 1pt, {
    place(line(start: (0pt, 3.5pt), end: (22pt, 3.5pt), stroke: pen))
    if many {
      place(line(start: (15pt, 3.5pt), end: (22pt, 0pt), stroke: pen))
      place(line(start: (15pt, 3.5pt), end: (22pt, 7pt), stroke: pen))
    } else {
      place(line(start: (18pt, 0pt), end: (18pt, 7pt), stroke: pen))
    }
    if end.starts-with("0") {
      place(dx: if many { 10pt } else { 12pt }, dy: 1pt,
        circle(radius: 2.5pt, fill: PAPER, stroke: pen))
    } else {
      place(line(start: (14pt, 0pt), end: (14pt, 7pt), stroke: pen))
    }
  })
}
#let _sheet-line-mark(dash) = box(width: 22pt, height: 7pt, baseline: 1pt,
  place(line(start: (0pt, 3.5pt), end: (22pt, 3.5pt),
    stroke: (paint: MUTED, thickness: 0.8pt, dash: dash))))

#let _sheet-relations(id, root, data, relations) = {
  let quote = _sheet-quote
  let rooted = data.filter(d => root != none and d.key.first() == root)
  let apart = data.filter(d => d not in rooted)
  let ground = _INSIDE.lighten(90%)
  let crosses(from, to) = relations.any(r => (
    from.any(d => d.id == r.from) and to.any(d => d.id == r.to)
  ))
  let label-side = if crosses(rooted, apart) and not crosses(apart, rooted) {
    "b"
  } else { "t" }
  let nodes(items) = items.map(d => " " + quote(d.id) + ";\n").join(default: "")
  // The names of a join between two keyed tables belong on the ground with them.
  let on-id(i) = "on " + str(i)
  let on-ground(r) = (r.from, r.to).all(name => rooted.any(d => d.id == name))
  let joins(inside) = relations.enumerate().filter(((_, r)) => (
    on-ground(r) == inside
  )).map(((i, r)) => " " + quote(on-id(i)) + " [shape=plaintext, style=solid,"
    + " width=0, height=0, margin=\"0.05,0.02\"];\n").join(default: "")
  let source(rank) = (
    "digraph {\n rankdir=" + rank + ";\n"
    + " graph [newrank=true, nodesep=0.25, ranksep=0.3];\n"
    + " node [shape=box, style=\"rounded,filled\", margin=\"0.1,0.06\","
    + " height=0.3, color=" + quote(MUTED.to-hex())
    + ", fillcolor=" + quote(PAPER.to-hex()) + ", penwidth=0.8];\n"
    + " edge [arrowsize=0.75, penwidth=0.8, color=" + quote(MUTED.to-hex())
    + "];\n"
    + " subgraph cluster_context {\n label=\"context\"; labeljust=l; margin=12;"
    + " style=rounded; penwidth=1.8; color=" + quote(_INSIDE.to-hex()) + ";\n"
    + if rooted.len() > 0 {
      (" subgraph cluster_root {\n label=\"root\"; labeljust=l; margin=11;"
        + " labelloc=" + label-side + ";"
        + " style=\"rounded,filled\"; penwidth=0; fillcolor="
        + quote(ground.to-hex()) + ";\n" + nodes(rooted)
        + joins(true) + " }\n")
    } else { "" }
    + nodes(apart) + joins(false) + " }\n"
    + relations.enumerate().map(((i, r)) => {
      let on = quote(on-id(i))
      let line = if r.by == "query" { ", style=dashed" } else { "" }
      " " + quote(r.to) + " -> " + on + " [dir=back, arrowtail="
      _SHEET-ENDS.at(r.there).first() + line + "];\n"
      " " + on + " -> " + quote(r.from) + " [arrowhead="
      _SHEET-ENDS.at(r.here).first() + line + "];\n"
    }).join(default: "")
    + "}"
  )
  // A line may pass where words stand, so the words keep their own background.
  let over(fill, body) = box(fill: fill, outset: (x: 2pt, y: 0.5pt), body)
  let labels = (:)
  for (i, r) in relations.enumerate() {
    labels.insert(on-id(i), over(
      if on-ground(r) { ground } else { PAPER },
      text(size: 8.5pt, fill: INK, r.on.join(", ")),
    ))
  }
  for d in data {
    labels.insert(d.id, align(center, {
      set par(leading: 0.5em, justify: false)
      _sheet-id(d.id)
      linebreak()
      text(size: 7.4pt, fill: MUTED, d.key.join(", "))
    }))
  }
  let inside = text.with(size: RENDERER-COMPACT, fill: _INSIDE.darken(25%))
  let clusters = (cluster_context: inside[*#id* · owns all these tables])
  if rooted.len() > 0 {
    clusters.insert("cluster_root", over(ground, inside[one set per *#root*]))
  }
  _sheet-solved(source, labels: labels, clusters: clusters)
  let used = relations.map(r => (r.here, r.there)).flatten()
  let lines = relations.map(r => r.by)
  let marks = _SHEET-ENDS.pairs().filter(((end, _)) => end in used)
    .map(((end, names)) => [#_sheet-end-mark(end) #names.last()])
  if "foreign-key" in lines { marks.push[#_sheet-line-mark(none) foreign key] }
  if "query" in lines { marks.push[#_sheet-line-mark("dashed") joined by queries only] }
  if root != none and rooted.len() > 0 and apart.len() > 0 {
    let swatch = box(width: 14pt, height: 7pt, baseline: 1pt, radius: 2pt, fill: ground)
    marks.push[#swatch beside it, not keyed by *#root*]
  }
  block(width: 100%, above: 6pt, below: 11pt, align(center, text(
    size: RENDERER-COMPACT, fill: MUTED, marks.map(box).join(h(13pt)),
  )))
}
