#!/usr/bin/env bash
set -euo pipefail

# A pre-commit runner may export the parent repository's Git directory, index,
# and object paths. Fixture repositories must use their own metadata when they
# create history.
unset GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_CONFIG GIT_CONFIG_PARAMETERS
unset GIT_CONFIG_COUNT GIT_OBJECT_DIRECTORY GIT_DIR GIT_WORK_TREE
unset GIT_IMPLICIT_WORK_TREE GIT_GRAFT_FILE GIT_INDEX_FILE
unset GIT_NO_REPLACE_OBJECTS GIT_REPLACE_REF_BASE GIT_PREFIX
unset GIT_SHALLOW_FILE GIT_COMMON_DIR

# Self-test for scripts/layer-integrity.
#
# THE AUTHORING SURFACE IS TYPST. A design document is a `design.typ` calling
# the library directly and its glossary a `CONTEXT.typ`; markdown authoring was
# removed, and a layer still holding a `design.md` or a `CONTEXT.md` is REFUSED
# rather than checked. So every fixture below authors Typst.
#
# THE REST OF THE LAYER STAYS MARKDOWN, and that boundary is the point of the
# migration: `docs/adr/NNNN-slug.md`, `docs/CONTEXT-MAP.md` and
# `docs/COVERAGE.md` are markdown artifacts, indexed by the markdown indexer,
# and every check that reads them must keep working exactly as it did. The
# markdown-only mechanisms — a fenced code block exempting its content, a
# mermaid `click` target resolving as a link — therefore keep their assertions,
# asked of a markdown artifact rather than of a design document.
#
# Builds throwaway fixture repos under a single mktemp -d and asserts the
# checker's exit code plus a distinguishing report string per scenario:
#   (a) clean single-context layer                     -> exit 0
#   (b) clean multi-context layer                      -> exit 0
#   (c) dangling term link (anchor absent)             -> exit 1
#   (d) near-miss anchors (#trem- typo, bare #term-)   -> exit 1 (fail-closed)
#   (e) ADR filename/anchor NNNN mismatch              -> exit 1
#   (f) CONTEXT.typ missing from CONTEXT-MAP.md        -> exit 1
#   (g) a per-context design.pdf (the layer renders as ONE) -> exit 1
#   (d4/d5) multi-line #section( indexes as an anchor  -> exit 0 / exit 1
#   (h) duplicate term id within one CONTEXT.typ       -> exit 1
#   (q2/q3) wrapped ADR citations vs real restatement  -> exit 0 / exit 1
#   (i) empty repo / no design layer                   -> exit 2 ("no design layer")
#   (j) usage error: too many args                     -> exit 2
#   (k) unresolvable schema (DESIGN_SCHEMA points off) -> exit 2
#   (s) copy-installed script reads its script-sibling schema -> exit 0
#   (t) generation debris (</content> line) in an ADR / COVERAGE.md -> exit 1
#   (u) debris shape inside a fenced code block (markdown) -> exit 0
#   (v) layer files colocated in a source directory -> exit 1 (mishomed)
#   (w) CONTEXT-MAP.md at repo root instead of docs/ -> exit 1 (mishomed)
#   (x) staleness advisory fires past the threshold -> exit 0 + advisory line
#   (y) staleness advisory silent under the threshold / without the schema key
#   (y2) decision-citation advisory counts the LIVE uncited decisions, excludes
#        a superseded one, stays silent on a fully-cited layer, tolerate-absent
#   (md) a layer still authored in markdown -> exit 2 (refused, names the file)
#   (instr) host README.md / AGENTS.md links into the layer and pending titles
#           resolve -> exit 0; a renamed section, a missing ADR or layer file,
#           an unknown or unreadable pending item -> exit 1 with path:line; a
#           superseded ADR -> advisory; docs/, symlinks, ignored and vendored
#           trees are out of scope
#   (nested) exact nested projects are checked independently by design-check;
#            stale/broken nested layers and invalid declarations fail loud
#
# Depends on no repo files beyond the checker + schema and leaves no
# artifacts behind. Accepts an optional path to the checker as $1
# (default: resolved from this script's location).

HERE="$(cd "$(dirname "$0")" && pwd)"
CHECK="${1:-$HERE/layer-integrity}"

if [ ! -x "$CHECK" ]; then
  echo "error: checker not found or not executable: $CHECK" >&2
  exit 2
fi

# The checker must resolve the schema from its own location; make sure a
# stray environment override does not leak into the scenarios.
unset DESIGN_SCHEMA || true

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

pass=0
fail=0

# assert_exit <expected-code> <label> -- <cmd...>
# Runs the command, captures exit code and combined output, checks the code,
# and stashes the output in LAST_OUT for follow-up content assertions.
LAST_OUT=""
assert_exit() {
  local expected="$1" label="$2"
  shift 3 # drop expected, label, and the literal "--"
  local out code
  set +e
  out="$("$@" 2>&1)"
  code=$?
  set -e
  LAST_OUT="$out"
  if [ "$code" -eq "$expected" ]; then
    echo "PASS: $label (exit $code)"
    pass=$((pass + 1))
  else
    echo "FAIL: $label -- expected exit $expected, got $code"
    echo "      output: $out"
    fail=$((fail + 1))
  fi
}

# assert_contains <needle> <label> -- checks LAST_OUT contains needle.
assert_contains() {
  local needle="$1" label="$2"
  if printf '%s' "$LAST_OUT" | grep -qF -- "$needle"; then
    echo "PASS: $label"
    pass=$((pass + 1))
  else
    echo "FAIL: $label -- output did not contain '$needle'"
    echo "      output: $LAST_OUT"
    fail=$((fail + 1))
  fi
}

# assert_not_contains <needle> <label> -- checks LAST_OUT lacks needle.
assert_not_contains() {
  local needle="$1" label="$2"
  if printf '%s' "$LAST_OUT" | grep -qF -- "$needle"; then
    echo "FAIL: $label -- output unexpectedly contained '$needle'"
    echo "      output: $LAST_OUT"
    fail=$((fail + 1))
  else
    echo "PASS: $label"
    pass=$((pass + 1))
  fi
}

# assert_count_at_least <needle> <minimum> <label> -- checks LAST_OUT.
assert_count_at_least() {
  local needle="$1" minimum="$2" label="$3"
  local count
  count=$(printf '%s' "$LAST_OUT" | grep -cF -- "$needle" || true)
  if [ "$count" -ge "$minimum" ]; then
    echo "PASS: $label ($count matches)"
    pass=$((pass + 1))
  else
    echo "FAIL: $label -- expected at least $minimum '$needle' matches, got $count"
    echo "      output: $LAST_OUT"
    fail=$((fail + 1))
  fi
}

# build_single <root> -- a healthy single-context Typst layer:
#   <root>/docs/design/CONTEXT.typ         two valid term declarations
#   <root>/docs/design/design.typ          cites a term + an ADR by CALL, links
#                                          a term by path, plus ignorable links
#                                          (external, non-design-ish relative)
#   <root>/docs/design/design-layer.pdf    the layer's ONE rendered document
#   <root>/docs/adr/0001-first-decision.md one anchor, in lockstep (MARKDOWN)
#
# The fixture is read by layer-integrity, a text scanner, and never compiled,
# so it is shaped like a real layer rather than made renderable.
build_single() {
  local root="$1"
  mkdir -p "$root/docs/design" "$root/docs/adr"

  cat >"$root/docs/design/CONTEXT.typ" <<'EOF'
#let terms = (
  (slug: "term-drift", title: [Drift],
   body: [The gap between the design layer and the implementation.]),
  (slug: "term-work-order", title: [Work Order],
   body: [A self-contained brief handed to a coding agent.]),
)
EOF

  cat >"$root/docs/adr/0001-first-decision.md" <<'EOF'
# 0001 — First decision

<a id="adr-0001"></a>

## Status

Accepted.

## Decision

Decisions are recorded as an append-only ADR ledger.
EOF

  cat >"$root/docs/design/design.typ" <<'EOF'
#let title = [Design]
#let body = [
  #section(title: "00 Foundation")[
    The system tracks #term("term-drift") between the layer and the system.
    The ledger holds the argument, #adr(1).
    A term also reachable by path: #link("CONTEXT.typ#term-work-order")[the brief].
  ]
  #section(title: "01 System at a glance")[
    An #link("https://example.com/spec")[external spec] and a non-design-ish
    relative link to a #link("../notes/plan.md")[missing note] are both
    ignored by the checker.
  ]
]
EOF

  # The layer's rendered document. Its CONTENT is irrelevant to every check
  # here — the artifact is binary and carries no anchors to index — so a stub
  # stands in for a real render. What matters is its NAME and its PLACE.
  printf '%%PDF-1.7 stub\n' >"$root/docs/design/design-layer.pdf"
}

# build_multi <root> -- a healthy multi-context Typst layer:
#   <root>/docs/CONTEXT-MAP.md             exact links to both CONTEXT.typ (MARKDOWN)
#   <root>/docs/design/design.typ          names both contexts by ctx() call + ADR
#   <root>/docs/design/design-layer.pdf    the layer's ONE rendered document
#   <root>/docs/adr/0001-first-decision.md one anchor, in lockstep (MARKDOWN)
#   <root>/docs/design/alpha/{design.typ,CONTEXT.typ}
#   <root>/docs/design/beta/{design.typ,CONTEXT.typ}
#   (no per-context PDF: a context renders as a chapter, not its own document)
#
# THE ROOT NAMES ITS CONTEXTS BY CALL, not by path. `#ctx("alpha")` is the
# reference form, so check 4's root-linkage half is asked of the root's ctx()
# arguments rather than of its link destinations.
build_multi() {
  local root="$1"
  mkdir -p "$root/docs/design/alpha" "$root/docs/design/beta" "$root/docs/adr"

  cat >"$root/docs/CONTEXT-MAP.md" <<'EOF'
# Context Map

- [Alpha](./design/alpha/CONTEXT.typ) — the alpha vocabulary.
- [Beta](./design/beta/CONTEXT.typ) — the beta vocabulary.
EOF

  cat >"$root/docs/adr/0001-first-decision.md" <<'EOF'
# 0001 — First decision

<a id="adr-0001"></a>

Decisions are recorded as an append-only ADR ledger.
EOF

  cat >"$root/docs/design/design.typ" <<'EOF'
#let title = [Design]
#let body = [
  #section(title: "00 Foundation")[
    The ledger holds the argument, #adr(1).
  ]
  #section(title: "01 System at a glance")[
    The layer carves the system into #ctx("alpha") and #ctx("beta").
  ]
]
EOF

  # The layer's rendered document. Its CONTENT is irrelevant to every check
  # here — the artifact is binary and carries no anchors to index — so a stub
  # stands in for a real render. What matters is its NAME and its PLACE.
  printf '%%PDF-1.7 stub\n' >"$root/docs/design/design-layer.pdf"

  cat >"$root/docs/design/alpha/CONTEXT.typ" <<'EOF'
#let terms = (
  (slug: "term-alpha-thing", title: [Alpha Thing],
   body: [The one thing alpha owns.]),
)
EOF

  cat >"$root/docs/design/alpha/design.typ" <<'EOF'
#let title = [Alpha design]
#let body = [
  #section(title: "00 Foundation")[
    Alpha is built around the #term("term-alpha-thing") and nothing else.
  ]
]
EOF

  cat >"$root/docs/design/beta/CONTEXT.typ" <<'EOF'
#let terms = (
  (slug: "term-beta-thing", title: [Beta Thing],
   body: [The one thing beta owns.]),
)
EOF

  cat >"$root/docs/design/beta/design.typ" <<'EOF'
#let title = [Beta design]
#let body = [
  #section(title: "00 Foundation")[
    Beta is built around the #term("term-beta-thing") and nothing else.
  ]
]
EOF
}

# build_public_layer <project-root> -- a minimal renderable Typst layer used by
# the public design-check wrapper. The root opts out of foundation cardinality
# because this fixture tests scope dispatch, not document vocabulary. The
# aggregate still renders a real PDF, so freshness failures are observable.
build_public_layer() {
  local project="$1"
  mkdir -p "$project/docs/design"
  cat >"$project/docs/design/design.typ" <<'EOF'
#let title = [Public test layer]
#let index_only = true
#let body = [The public gate checks this layer.]
EOF
}

# render_public_layer <project-root> -- render the fixture through the same
# public render app that design-check's bundle supplies. A direct test run has
# no app, so callers guard the whole public-wrapper section below.
render_public_layer() {
  local project="$1"
  local layer="$project/docs/design"
  if [ ! -f "$layer/.render/designlib.typ" ]; then
    bash "$HERE/render-project" "$HERE/../schema/design-schema.json" \
      "$layer/.render" >/dev/null
  fi
  DESIGN_LIB_DIR="$layer/.render" "$DESIGN_RENDER_APP" "$layer" \
    "$layer/design-layer.pdf" >/dev/null 2>&1
}

# --- Scenario (a): clean single-context -> exit 0 ---------------------------
SA="$TMP/a"
build_single "$SA"
assert_exit 0 "clean single-context layer" -- "$CHECK" "$SA"
assert_contains "layer-integrity OK" "clean single-context prints the OK summary"

# Default repo-root is "." — running from inside the fixture, no args.
assert_exit 0 "default repo-root is the cwd" -- bash -c 'cd "$1" && "$0"' "$CHECK" "$SA"
assert_contains "layer-integrity OK" "default-root run prints the OK summary"

# --- Scenario (b): clean multi-context -> exit 0 -----------------------------
SB="$TMP/b"
build_multi "$SB"
assert_exit 0 "clean multi-context layer" -- "$CHECK" "$SB"
assert_contains "layer-integrity OK" "clean multi-context prints the OK summary"

# --- Scenario (c): dangling term link -> exit 1 ------------------------------
SC="$TMP/c"
build_single "$SC"
cat >"$SC/docs/design/design.typ" <<'EOF'
#let title = [Design]
#let body = [
  #section(title: "00 Foundation")[
    The system tracks #link("CONTEXT.typ#term-missing-term")[drift] here.
  ]
]
EOF
assert_exit 1 "dangling term link is a violation" -- "$CHECK" "$SC"
assert_contains "dangling term anchor" "report flags the dangling term anchor"
assert_contains "term-missing-term" "report names the missing term id"

# --- Scenario (d): near-miss anchors -> exit 1 (fail-closed) ------------------
# A #trem- typo and a bare #term- (no slug) both LOOK design-ish and must be
# violations, never silent skips.
SD="$TMP/d"
build_single "$SD"
cat >"$SD/docs/design/design.typ" <<'EOF'
#let title = [Design]
#let body = [
  #section(title: "00 Foundation")[
    The system tracks #link("CONTEXT.typ#trem-drift")[drift] between artifacts.
    A slugless anchor is just as broken: #link("CONTEXT.typ#term-")[bad].
  ]
]
EOF
assert_exit 1 "near-miss anchors are violations" -- "$CHECK" "$SD"
assert_contains "malformed anchor" "report flags the near-miss as malformed"
assert_contains "trem-drift" "report names the #trem- typo"
assert_contains "'#term-'" "report names the slugless #term-"

# --- Scenario (d2): section anchors -> accepted, and resolved ----------------
# design_doc.generation.link_rewrite documents `foo/design.typ#02-x`, so a link
# into a SECTION of a design document is legal alongside term and adr anchors.
# It must resolve like any other: a real section passes, an invented one fails.
# The section's rendered id comes from the `#section(title: "…")` argument, by
# the same slug rule the schema declares.
SD2="$TMP/d2"
build_single "$SD2"
cat >"$SD2/docs/design/design.typ" <<'EOF'
#let title = [Design]
#let body = [
  #section(title: "00 Foundation")[
    A pointer into a real section: #link("design.typ#02-the-artifact-trio")[the trio].
  ]
  #section(title: "02 The artifact trio")[
    The section the link above resolves to, named by its own heading text.
  ]
]
EOF
assert_exit 0 "a section anchor resolving to a real section passes" -- "$CHECK" "$SD2"

SD3="$TMP/d3"
build_single "$SD3"
cat >"$SD3/docs/design/design.typ" <<'EOF'
#let title = [Design]
#let body = [
  #section(title: "00 Foundation")[
    A pointer into a section that does not exist:
    #link("design.typ#99-not-a-section")[nowhere].
  ]
]
EOF
assert_exit 1 "a section anchor with no such section is a violation" -- "$CHECK" "$SD3"
assert_contains "dangling section anchor" "report names it as a dangling section anchor"

# --- Scenario (d4): a MULTI-LINE section call indexes as an anchor -----------
# THE REAL AUTHORING STYLE OPENS A SECTION ACROSS LINES. Every fixture above
# spells `#section(title: "…")` on one line, which is the convenient spelling
# and not the one consumer repos use:
#
#   #section(
#     title: "04 The catalog gate",
#     body: [ … ]
#   )
#
# The section scan ran per line, so `\s*` between `section(` and `title:` could
# never cross the newline and every multi-line section fell out of the anchor
# index. Measured on a real layer: 4 of 10 sections indexed, and all 16 distinct
# cross-document section anchors were reported dangling — a 100% rejection rate,
# which is the signature of a check matching nothing. A single-line section is
# asserted alongside so the fix is proved to have ADDED the multi-line form
# rather than swapped which spelling works.
SD4="$TMP/d4"
build_single "$SD4"
cat >"$SD4/docs/design/design.typ" <<'EOF'
#let title = [Design]
#let body = [
  #section(
    title: "00 Foundation",
    body: [
      A pointer into a multi-line section:
      #link("design.typ#04-the-catalog-gate")[the gate].
      And one into a single-line subsection:
      #link("design.typ#031-the-composition-mechanism")[the mechanism].
    ],
  )
  #section(
    title: "04 The catalog gate",
    lead: "The gate that keeps ship-status skills discoverable.",
    body: [
      The section the first link resolves to, opened across several lines
      exactly as a real design document opens one.
    ],
  )
  #subsection(title: "031 The composition mechanism")[
    The single-line spelling, which indexed correctly all along.
  ]
]
EOF
assert_exit 0 "a multi-line #section( anchor resolves" -- "$CHECK" "$SD4"
assert_contains "layer-integrity OK" "multi-line section run stays clean"
assert_not_contains "dangling section anchor" \
  "neither the multi-line nor the single-line section is reported dangling"

# The discriminating half: with multi-line sections indexed, an anchor naming a
# section that genuinely does not exist must STILL fail. Without this, a fix
# that indexed every string in the file would pass the assertion above.
SD5="$TMP/d5"
build_single "$SD5"
cat >"$SD5/docs/design/design.typ" <<'EOF'
#let title = [Design]
#let body = [
  #section(
    title: "00 Foundation",
    body: [
      A pointer into a section nobody wrote:
      #link("design.typ#07-not-a-real-section")[nowhere].
    ],
  )
  #section(
    title: "04 The catalog gate",
    body: [
      A real multi-line section, which is not the one linked above.
    ],
  )
]
EOF
assert_exit 1 "an invented section anchor still fails once multi-line sections index" \
  -- "$CHECK" "$SD5"
assert_contains "dangling section anchor" "the invented section is reported dangling"
assert_contains "07-not-a-real-section" "report names the invented section id"

# --- Scenario (d6): content-only section titles resolve ----------------------
# The renderer owns visible numbering. A title is content only, and its anchor
# follows that content rather than a manually maintained display number.
SD6="$TMP/d6"
build_single "$SD6"
cat >"$SD6/docs/design/design.typ" <<'EOF'
#let title = [Design]
#let body = [
  #section(
    title: "The primitive",
    body: [
      #link("design.typ#the-composition-mechanism")[the mechanism].
      #link("design.typ#the-primitive")[the primitive].
    ],
  )
  #subsection(
    title: "The composition mechanism",
    body: [
      The content title owns this anchor.
    ],
  )
]
EOF
assert_exit 0 "a content-only subsection anchor resolves" -- "$CHECK" "$SD6"
assert_contains "layer-integrity OK" "content-only subsection run stays clean"
assert_not_contains "dangling section anchor" \
  "neither content-only section is reported dangling"

# A legacy manually numbered spelling must not resolve.
SD7="$TMP/d7"
build_single "$SD7"
cat >"$SD7/docs/design/design.typ" <<'EOF'
#let title = [Design]
#let body = [
  #section(
    title: "The primitive",
    body: [
      #link("design.typ#03-the-composition-mechanism")[the mechanism].
    ],
  )
  #subsection(
    title: "The composition mechanism",
    body: [
      The title supplies the real anchor.
    ],
  )
]
EOF
assert_exit 1 "a numbered section spelling is not a valid section id" -- "$CHECK" "$SD7"
assert_contains "dangling section anchor" "the wrong spelling is reported dangling"

# --- Scenario (d8): title punctuation collapses to a hyphen ------------------
SD8="$TMP/d8"
build_single "$SD8"
cat >"$SD8/docs/design/design.typ" <<'EOF'
#let title = [Design]
#let body = [
  #section(
    title: "Foundation",
    body: [
      #link("design.typ#the-renderer-reads-design-typ")[the renderer].
    ],
  )
  #subsection(
    title: "The renderer reads design.typ",
    body: [
      The title's dot becomes a hyphen.
    ],
  )
]
EOF
assert_exit 0 "a title dot collapses to a hyphen" -- "$CHECK" "$SD8"
assert_contains "layer-integrity OK" "title-punctuation run stays clean"
assert_not_contains "dangling section anchor" "the title-punctuation heading resolves"

# --- Scenario (d10): THE ANTI-DRIFT PROPERTY, asserted directly --------------
# The slug rule belongs to the ANCHOR, not to the notation the target was
# written in, so the SAME heading text must yield the SAME id on both sides.
# Both indexers now call one section_slug, and this asserts they AGREE on the
# id for one heading text.
#
# THE ASSERTION IS MADE AT THE UNIT LEVEL, DELIBERATELY, because no end-to-end
# fixture can currently observe the markdown side of this property.
# `section_ids` is consulted only on a link's TARGET, and the schema's
# design_ish_markers make the only markdown targets the ADR files — whose
# fragments classify as `adr`, never as `section`. COVERAGE.md and
# CONTEXT-MAP.md are not design-ish targets at all. So the markdown heading slug
# is unreachable through a link today: a black-box fixture that breaks it still
# passes, which was measured rather than assumed. Asserting through the gate
# here would produce a test that reports agreement while examining one side.
#
# The two readers are therefore called directly on the same heading text and
# their ids compared, which is the property itself rather than a proxy for it.
# The Typst side keeps its end-to-end coverage in d6/d7/d8 above.
SD10="$TMP/d10"
python3 - "$CHECK" <<'PY'
import importlib.util, json, os, sys, tempfile

spec = importlib.util.spec_from_loader("layer_integrity", None)
mod = importlib.util.module_from_spec(spec)
mod.__dict__["__name__"] = "layer_integrity_under_test"
exec(compile(open(sys.argv[1]).read(), sys.argv[1], "exec"), mod.__dict__)

index_markdown = mod.__dict__["index_markdown"]
index_typst = mod.__dict__["index_typst"]
load_schema = mod.__dict__["load_schema"]
locate_schema = mod.__dict__["locate_schema"]

schema = load_schema(locate_schema(sys.argv[1]))
tmp = tempfile.mkdtemp()

# THE REAL INDEXERS ARE CALLED, never a local re-implementation of their logic.
# A test that mirrors the rule instead of invoking it passes while the shipped
# function is broken — measured: a hand-rolled copy of index_markdown's slug
# path reported agreement with the markdown reader gutted underneath it.
def markdown_id(heading: str) -> str:
    p = os.path.join(tmp, "COVERAGE.md")
    with open(p, "w") as fh:
        fh.write(heading + "\n\nBody text under the heading.\n")
    ids = index_markdown(p, "COVERAGE.md", schema).section_ids
    return sorted(ids)[0] if ids else ""

def typst_id(title: str) -> str:
    p = os.path.join(tmp, "design.typ")
    # Real Typst: a DOUBLE-quoted title, in the multi-line authoring style.
    # json.dumps gives double quotes and escapes correctly; repr() would emit
    # Python's single quotes, which TYPST_SECTION_RE does not match — and a
    # helper that silently indexes nothing is the failure this suite exists to
    # catch, so the fixture must be genuine Typst.
    with open(p, "w") as fh:
        fh.write(
            "#let body = [\n  #section(\n    title: %s,\n"
            "    body: [ Body text under the section. ],\n  )\n]\n"
            % json.dumps(title, ensure_ascii=False)
        )
    ids = index_typst(p, "design.typ", schema).section_ids
    return sorted(ids)[0] if ids else ""

cases = [
    ("The artifact trio", "the-artifact-trio"),
    ("The pending ledger", "the-pending-ledger"),
    ("Token coverage — the semantic look is total",
     "token-coverage-the-semantic-look-is-total"),
    ("The renderer reads design.typ", "the-renderer-reads-design-typ"),
]

failed = 0
for title, expected in cases:
    md = markdown_id("### " + title)
    tp = typst_id(title)
    if md != tp:
        print(f"FAIL: markdown/Typst slug drift for {title!r}: {md!r} != {tp!r}")
        failed += 1
    elif tp != expected:
        print(f"FAIL: slug for {title!r} is {tp!r}, schema requires {expected!r}")
        failed += 1
    else:
        print(f"PASS: both notations derive {tp!r}")

sys.exit(1 if failed else 0)
PY
if [ $? -eq 0 ]; then
  echo "PASS: markdown and Typst derive the same schema-correct id for one heading"
  pass=$((pass + 1))
else
  echo "FAIL: markdown and Typst disagree on a section id"
  fail=$((fail + 1))
fi

# --- Scenario (e): ADR filename/anchor mismatch -> exit 1 --------------------
# THE ADRs STAY MARKDOWN. Check 2 reads them with the markdown indexer and
# asserts the same lockstep it always did.
SE="$TMP/e"
build_single "$SE"
cat >"$SE/docs/adr/0002-second-decision.md" <<'EOF'
# 0002 — Second decision

<a id="adr-0003"></a>

The anchor disagrees with the filename.
EOF
assert_exit 1 "adr filename/anchor mismatch is a violation" -- "$CHECK" "$SE"
assert_contains "adr lockstep mismatch" "report flags the lockstep break"
assert_contains "0002-second-decision.md" "report names the offending ADR"

# --- Scenario (f): CONTEXT.typ missing from the map -> exit 1 -----------------
SF="$TMP/f"
build_multi "$SF"
cat >"$SF/docs/CONTEXT-MAP.md" <<'EOF'
# Context Map

- [Alpha](./design/alpha/CONTEXT.typ) — the alpha vocabulary.
EOF
assert_exit 1 "unmapped glossary is a violation" -- "$CHECK" "$SF"
assert_contains "unmapped glossary" "report flags the map gap"
assert_contains "docs/design/beta/CONTEXT.typ" "report names the unmapped context"

# --- Scenario (f2): a context the root does not name -> exit 1 ---------------
# CHECK 4's ROOT-LINKAGE HALF, in the vocabulary the notation actually uses.
# The reference is a CALL carrying a bare name, so the question "is any domain
# design document orphaned from the root" is asked against the root's ctx()
# arguments. This half had no coverage: asked of a markdown root it returned
# early on anything else, so once markdown authoring was removed the early
# return was unconditional and the check examined nothing while still reading
# as enforcement.
SF2="$TMP/f2"
build_multi "$SF2"
cat >"$SF2/docs/design/design.typ" <<'EOF'
#let title = [Design]
#let body = [
  #section(title: "00 Foundation")[
    The ledger holds the argument, #adr(1).
  ]
  #section(title: "01 System at a glance")[
    The layer names #ctx("alpha") and forgets the other context entirely.
  ]
]
EOF
assert_exit 1 "a context the root never names is a violation" -- "$CHECK" "$SF2"
assert_contains "unindexed domain design doc" "report flags the unindexed context"
assert_contains "docs/design/beta/design.typ" "report names the orphaned design doc"
assert_contains 'ctx("…") call' "report names the reference form it looked for"
# The context the root DOES name is not reported, so the check discriminates
# rather than rejecting every context it sees.
assert_not_contains "docs/design/alpha/design.typ: unindexed" \
  "the named context is not reported as unindexed"

# --- Scenario (g): orphan design.pdf -> exit 1 -------------------------------
SG="$TMP/g"
build_single "$SG"
mkdir -p "$SG/docs/design/tool"
printf '%%PDF-1.7 stub\n' >"$SG/docs/design/tool/design.pdf"
assert_exit 1 "a per-context design.pdf is a violation" -- "$CHECK" "$SG"
assert_contains "mishomed layer artifact" "report flags it as mishomed"
assert_contains "docs/design/tool/design.pdf" "report names the stray file"

# --- Scenario (h): duplicate term id -> exit 1 --------------------------------
# A glossary declaring one slug twice: the second declaration silently shadows
# the first, and every citation of it resolves to whichever the renderer kept.
SH="$TMP/h"
build_single "$SH"
cat >"$SH/docs/design/CONTEXT.typ" <<'EOF'
#let terms = (
  (slug: "term-drift", title: [Drift],
   body: [The gap between the design layer and the implementation.]),
  (slug: "term-drift", title: [Drift Again],
   body: [The same id declared twice over.]),
)
EOF
assert_exit 1 "duplicate term id is a violation" -- "$CHECK" "$SH"
assert_contains "duplicate term id" "report flags the duplicate"
assert_contains "term-drift" "report names the duplicated id"

# --- Scenario (i): empty repo / no layer -> exit 2, distinct message ----------
SI="$TMP/i"
mkdir -p "$SI/src"
echo "just code" >"$SI/src/main.txt"
assert_exit 2 "repo without a design layer is an IO-level error" -- "$CHECK" "$SI"
assert_contains "no design layer" "report says 'no design layer' distinctly"
assert_contains "no design.typ, CONTEXT.typ" "the message names the Typst entry points"

# --- Scenario (j): usage error (too many args) -> exit 2 ----------------------
assert_exit 2 "too many args is a usage error" -- "$CHECK" "$SA" extra-arg

# --- Scenario (k): unresolvable schema -> exit 2 ------------------------------
assert_exit 2 "missing schema is an error" -- \
  env DESIGN_SCHEMA=/nonexistent/design-schema.json "$CHECK" "$SA"
assert_contains "design schema not found" "report names the schema gap"

# --- Scenario (l): dangling sibling adr-ish link -> exit 1 --------------------
# The observed e2e hole: an adr-ish filename linked as a sibling path with no
# fragment matches no filename/substring/dir marker, but the schema's re:
# markers classify it design-ish — and the file does not exist.
SL="$TMP/l"
build_single "$SL"
cat >>"$SL/docs/design/design.typ" <<'EOF'
#section(title: "03 Storage")[
  Storage: #link("adr-0001-storage-envelope.md")[ADR-0001].
]
EOF
assert_exit 1 "dangling sibling adr-ish link is a violation" -- "$CHECK" "$SL"
assert_contains "dangling link" "report flags the unresolvable adr-ish link"
assert_contains "adr-0001-storage-envelope.md" "report names the missing adr-ish target"

# --- Scenario (m): adr-ish file existing outside the ADR dir -> exit 1 --------
# Same link, but the stray file exists next to design.typ: still a violation —
# an adr-ish target must live in the canonical ADR dir.
SM="$TMP/m"
build_single "$SM"
cat >>"$SM/docs/design/design.typ" <<'EOF'
#section(title: "03 Storage")[
  Storage: #link("adr-0001-storage-envelope.md")[ADR-0001].
]
EOF
cat >"$SM/docs/design/adr-0001-storage-envelope.md" <<'EOF'
# A stray ADR-looking file living outside docs/adr
EOF
assert_exit 1 "adr-ish file outside the ADR dir is a violation" -- "$CHECK" "$SM"
assert_contains "stray adr-ish file" "report flags the stray adr-ish target"

# --- Scenario (n): legal fragment-less link to a canonical ADR -> exit 0 ------
# A fragment-less link to an existing, lockstep-valid docs/adr/NNNN-slug.md is
# legal: the file resolves and check 2 owns its lockstep.
SN="$TMP/n"
build_single "$SN"
cat >>"$SN/docs/design/design.typ" <<'EOF'
#section(title: "03 The decision")[
  The full decision: #link("../adr/0001-first-decision.md")[ADR 1].
]
EOF
assert_exit 0 "fragment-less link to a canonical lockstep-valid ADR is legal" -- "$CHECK" "$SN"
assert_contains "layer-integrity OK" "legal adr link run stays clean"

# --- Scenario (o): verbatim-duplicated prose -> exit 1 -----------------------
# Restatement instead of a cross-link: the same prose sentence appears twice
# within one design.typ.
SO="$TMP/o"
build_single "$SO"
cat >>"$SO/docs/design/design.typ" <<'EOF'
#section(title: "02 Restatement")[
  The system tracks drift between the design layer and the implementation.
  Some interleaving prose that keeps the two copies apart in the file.
  The system tracks drift between the design layer and the implementation.
]
EOF
assert_exit 1 "verbatim-duplicated prose is a violation" -- "$CHECK" "$SO"
assert_contains "duplicate prose" "report flags the duplicated prose"
assert_contains "The system tracks drift between the design layer" \
  "report quotes the duplicated sentence"
assert_contains "appears 2x" "report counts the occurrences"

# --- Scenario (o2): a REPEATED CALL LINE is not duplicate prose -> exit 0 ----
# THE UNIT IS PROSE, NOT THE SOURCE LINE, and this is the direction that makes
# the check usable. Under a call notation a repeated line is usually the syntax
# working: an entity census writes `#attribute(provenance: "authored")[` once
# per attribute, and every section opens with the same `#section(` head.
# Counting lines would fail every well-formed layer, which trains a reader to
# ignore the check and hides the restatement it exists to catch.
SO2="$TMP/o2"
build_single "$SO2"
cat >>"$SO2/docs/design/design.typ" <<'EOF'
#section(title: "02 The entity census")[
  #attribute(provenance: "authored")[one]
  #attribute(provenance: "authored")[two]
  #attribute(provenance: "authored")[three]
]
#section(title: "03 The second census")[
  #attribute(provenance: "authored")[four]
  #attribute(provenance: "authored")[five]
]
EOF
assert_exit 0 "a repeated call line is not duplicate prose" -- "$CHECK" "$SO2"
assert_contains "layer-integrity OK" "repeated-call run stays clean"
assert_not_contains "duplicate prose" "no duplicate reported for a repeated call line"

# --- Scenario (o3): a repeated LIST OF NAMES states nothing -> exit 0 ---------
# Workflows that share data each list it. The exemption covers a run that is
# entirely quoted names and nothing wider: the same list beside prose counts.
SO3="$TMP/o3"
build_single "$SO3"
cat >>"$SO3/docs/design/design.typ" <<'EOF'
#let one = (
  facts: ("offers", "switches", "periods", "uses"),
  saves: ("offers", "switches", "periods", "uses"),
)
EOF
assert_exit 0 "a repeated list of names is not duplicate prose" -- "$CHECK" "$SO3"
assert_not_contains "duplicate prose" "no duplicate reported for a repeated name list"
SO5="$TMP/o5"
build_single "$SO5"
cat >>"$SO5/docs/design/design.typ" <<'EOT'
#let one = (
  refers: ((to: "tariffs", cardinality: "0..n : 1", on: ("house_id", "number = switch"), by: "foreign-key"),),
  refers: ((to: "tariffs", cardinality: "0..n : 1", on: ("house_id", "number = switch"), by: "foreign-key"),),
)
EOT
assert_exit 0 "two tables may refer to a third in the same way" -- "$CHECK" "$SO5"
SO6="$TMP/o6"
build_single "$SO6"
cat >>"$SO6/docs/design/design.typ" <<'EOT'
#let one = (
  (cardinality: "0..n : 1", holds: [the price a household pays each month]),
  (cardinality: "0..n : 1", holds: [the price a household pays each month]),
)
EOT
assert_exit 1 "prose beside a cardinality still counts" -- "$CHECK" "$SO6"
SO4="$TMP/o4"
build_single "$SO4"
cat >>"$SO4/docs/design/design.typ" <<'EOF'
#let one = (
  (over: ("offers", "switches"), by: [closing refuses while one is open]),
  (over: ("offers", "switches"), by: [closing refuses while one is open]),
)
EOF
assert_exit 1 "prose beside a list of names still counts" -- "$CHECK" "$SO4"
assert_contains "duplicate prose" "report flags the prose the names stand beside"

# --- Scenario (p): repeated TRIVIAL fragments -> exit 0 (no false positive) ---
# Closing brackets, bare call heads, and short lone markers all legitimately
# repeat; none may trip the duplicate check.
SP="$TMP/p"
build_single "$SP"
cat >>"$SP/docs/design/design.typ" <<'EOF'
#section(title: "02 Invariants")[
  #invariant(
    title: "First",
    enforcement: "convention",
  )[
    An invariant statement long enough to count as prose, stated once.
  ]
  #invariant(
    title: "Second",
    enforcement: "convention",
  )[
    A different invariant statement, also long enough to count as prose.
  ]
  TODO
  A closing sentence with enough length to count as real prose here.
  TODO
]
EOF
assert_exit 0 "repeated trivial fragments do not false-positive" -- "$CHECK" "$SP"
assert_contains "layer-integrity OK" "trivial-repeat run stays clean"
assert_not_contains "duplicate prose" "no duplicate reported for trivial repeats"

# --- Scenario (q): repeated citation-only fragment -> exit 0 ------------------
# "Cited, never restated" makes citations the legal form of repetition: a
# fragment consisting entirely of citation calls (plus punctuation) may repeat.
SQ="$TMP/q"
build_single "$SQ"
cat >>"$SQ/docs/design/design.typ" <<'EOF'
#section(title: "02 Citations")[
  #adr(1) and #term("term-drift") and #ctx("design").
  Prose in between the two citations of the very same decision record.
  #adr(1) and #term("term-drift") and #ctx("design").
]
EOF
assert_exit 0 "repeated citation-only fragment is legal" -- "$CHECK" "$SQ"
assert_not_contains "duplicate prose" "no duplicate reported for repeated citations"

# --- Scenario (q2): two DISTINCT wrapped ADR citations are not duplicates -----
# The citation helper is imported at the citing site, which is how a real
# glossary cites a decision:
#
#   (#{ import "../refs.typ": adr; adr(63) }).],
#
# Only the inner `adr(63)` was recognised as a citation and removed, leaving the
# import preamble behind as the entire surviving "prose". Two citations of
# DIFFERENT decisions then normalised to the identical string
# `#{ import "../refs.typ": adr; } .`, and the duplicate check reported
# restatement across two lines that restate nothing. Two different ADR citations
# are not duplicated prose.
SQ2="$TMP/q2"
build_single "$SQ2"
cat >"$SQ2/docs/design/CONTEXT.typ" <<'EOF'
#let terms = (
  (slug: "term-drift", title: [Drift],
   body: [The gap between the design layer and the implementation.
      Every part binds at every write, ask, and report moment
      (#{ import "../refs.typ": adr; adr(1) }).],
  ),
  (slug: "term-work-order", title: [Work Order],
   body: [A self-contained brief handed to a coding agent.
      A word can name its concept and still strand a reader, and both bind
      (#{ import "../refs.typ": adr; adr(1) }).],
  ),
)
EOF
assert_exit 0 "two distinct wrapped ADR citations are not duplicate prose" -- "$CHECK" "$SQ2"
assert_contains "layer-integrity OK" "wrapped-citation run stays clean"
assert_not_contains "duplicate prose" "no duplicate reported for the import preamble"

# --- Scenario (q3): REAL duplicated prose is STILL caught --------------------
# The guard on the exemption above. A fix that excused too much would silence
# the check entirely, so the restated sentence sits ON THE SAME LINE as the
# wrapped citation. That placement is what makes this test load-bearing: an
# over-broad fix — exempting any LINE that carries an import preamble, rather
# than removing just the citation it wraps — still passes a fixture whose
# duplicated prose sits on a separate line, and would ship a check that silently
# stopped detecting restatement. Here the exemption and the restatement occupy
# one line, so excusing too much is caught.
SQ3="$TMP/q3"
build_single "$SQ3"
cat >"$SQ3/docs/design/CONTEXT.typ" <<'EOF'
#let terms = (
  (slug: "term-drift", title: [Drift],
   body: [A gap opens up between the two sides of the repository.
      The layer and the system disagree about what was actually built (#{ import "../refs.typ": adr; adr(1) }).],
  ),
  (slug: "term-work-order", title: [Work Order],
   body: [A brief handed to a coding agent, carrying its own context.
      The layer and the system disagree about what was actually built (#{ import "../refs.typ": adr; adr(1) }).],
  ),
)
EOF
assert_exit 1 "genuinely restated prose is still a violation" -- "$CHECK" "$SQ3"
assert_contains "duplicate prose" "report still flags real restatement"
assert_contains "The layer and the system disagree about what was actually built" \
  "report quotes the genuinely duplicated sentence"

# --- Scenario (r): gitignored broken layer is pruned -> exit 0 ----------------
# When the target root is a git repo, gitignored trees are not part of the
# system: a broken design layer inside one must not surface. (Every other
# fixture is a plain directory, proving the non-git full-scan fallback.)
SR="$TMP/r"
build_single "$SR"
git -C "$SR" init -q
printf 'scratch/\n' >"$SR/.gitignore"
mkdir -p "$SR/scratch/sub"
cat >"$SR/scratch/design.typ" <<'EOF'
#let title = [Scratch design]
#let body = [
  #section(title: "00 Foundation")[
    A dangling design-ish link: #link("CONTEXT.typ#term-nope")[nope].
  ]
]
EOF
cat >"$SR/scratch/CONTEXT.typ" <<'EOF'
#let terms = (
  (slug: "term-dup", title: [Dup], body: [First declaration.]),
  (slug: "term-dup", title: [Dup Again], body: [Second declaration of the id.]),
)
EOF
printf '%%PDF-1.7 stub\n' >"$SR/scratch/sub/design.pdf"
assert_exit 0 "gitignored broken layer is pruned from discovery" -- "$CHECK" "$SR"
assert_contains "layer-integrity OK" "gitignored-scratch run stays clean"
assert_not_contains "scratch/" "no violation mentions the gitignored tree"

# A gitignored MARKDOWN design doc is likewise pruned, so the migration
# refusal cannot be tripped by a tree that is not part of the system.
SR2="$TMP/r2"
build_single "$SR2"
git -C "$SR2" init -q
printf 'scratch/\n' >"$SR2/.gitignore"
mkdir -p "$SR2/scratch"
echo "# a legacy markdown design doc, gitignored" >"$SR2/scratch/design.md"
assert_exit 0 "a gitignored markdown design doc does not trip the refusal" -- "$CHECK" "$SR2"
assert_not_contains "authored in Markdown" "the pruned markdown file is never seen"

# --- Scenario (r3): a git hook's environment does not move the work tree ------
# A pre-commit hook runs with GIT_DIR (and GIT_INDEX_FILE) exported and no
# GIT_WORK_TREE. Git then takes the current directory as the top of the work
# tree, so a check of a NESTED project root read the repository's ignore rules
# from the wrong place and walked its gitignored build/ tree as layer files.
# The checker locates the repository from the path it is given, never from an
# inherited environment.
SR3="$TMP/r3"
mkdir -p "$SR3"
git -C "$SR3" init -q
printf 'build/\n' >"$SR3/.gitignore"
build_single "$SR3/sub"
mkdir -p "$SR3/sub/build/packages/dep/docs"
printf '# Coverage\n\n| Part | Owner |\n| --- | --- |\n| x | [ADR](adr/0009-gone.md#adr-0009) |\n' \
  >"$SR3/sub/build/packages/dep/docs/COVERAGE.md"
assert_exit 0 "a nested root under a hook's GIT_DIR still prunes ignored trees" -- \
  env GIT_DIR="$SR3/.git" GIT_INDEX_FILE="$SR3/.git/index" "$CHECK" "$SR3/sub"
assert_not_contains "build/packages" "no violation mentions the ignored build tree"

# --- Scenario (s): copy-installed sibling schema lookup -> exit 0 -------------
# The distribution contract (scripts_contract.distribution) copy-installs the
# checker and design-schema.json side by side in a target repo's scripts/.
# Prove the checker resolves that script-sibling copy: install both into a
# bare bin dir whose parent has NO schema/ directory, so only the sibling
# lookup can succeed.
SS="$TMP/s"
build_single "$SS"
INSTALL="$TMP/s-install/scripts"
mkdir -p "$INSTALL"
cp "$CHECK" "$INSTALL/layer-integrity"
cp "$HERE/../schema/design-schema.json" "$INSTALL/design-schema.json"
chmod +x "$INSTALL/layer-integrity"
assert_exit 0 "copy-installed checker resolves its script-sibling schema" -- \
  "$INSTALL/layer-integrity" "$SS"
assert_contains "layer-integrity OK" "sibling-schema run prints the OK summary"

# --- Scenario (t): generation debris in layer artifacts -> exit 1 -------------
# A generation-wrapper artifact line (a literal </content>, surrounding
# whitespace allowed) inside a layer artifact is writer leakage, never
# content. The patterns come from the schema
# (layer_layout.generation_debris_patterns), never from the script. The
# artifact set spans BOTH notations: a markdown ADR, a markdown COVERAGE.md,
# and a Typst design document.
ST="$TMP/t"
build_single "$ST"
printf '</content>\n' >>"$ST/docs/adr/0001-first-decision.md"
cat >"$ST/docs/COVERAGE.md" <<'EOF'
# Coverage

| Part | Status   |
| ---- | -------- |
| core | captured |

  </content>
EOF
assert_exit 1 "generation debris in layer artifacts is a violation" -- "$CHECK" "$ST"
assert_contains "generation debris" "report flags the debris line"
assert_contains "0001-first-decision.md" "report names the ADR carrying debris"
assert_contains "COVERAGE.md" "report catches whitespace-surrounded debris in COVERAGE.md"

ST2="$TMP/t2"
build_single "$ST2"
printf '</content>\n' >>"$ST2/docs/design/design.typ"
assert_exit 1 "generation debris in a design.typ is a violation" -- "$CHECK" "$ST2"
assert_contains "generation debris" "report flags debris in the Typst design doc"
assert_contains "docs/design/design.typ" "report names the design doc carrying debris"

# --- Scenario (u): debris shape inside a fenced code block -> exit 0 ----------
# An example of the wrapper line inside a fence is documentation, not leakage.
# The exemption is a MARKDOWN mechanism — fence tracking belongs to the
# markdown indexer — so it is asserted of a markdown layer artifact, which is
# where a fenced example now lives.
SU="$TMP/u"
build_single "$SU"
cat >"$SU/docs/COVERAGE.md" <<'EOF'
# Coverage

| Part | Status   |
| ---- | -------- |
| core | captured |

The wrapper line, shown as an example rather than leaked:

```text
</content>
```
EOF
assert_exit 0 "a fenced </content> example is not debris" -- "$CHECK" "$SU"
assert_not_contains "generation debris" "no debris reported for the fenced example"

# --- Scenario (v): layer files colocated in a source dir -> exit 1 ------------
# The layer lives entirely under docs/ (schema layer_layout.homing): a
# context's design.typ/CONTEXT.typ sitting inside a source directory is a
# mishomed stray, however internally well-formed.
SV="$TMP/v"
build_single "$SV"
mkdir -p "$SV/src/alpha"
cat >"$SV/src/alpha/CONTEXT.typ" <<'EOF'
#let terms = (
  (slug: "term-alpha-thing", title: [Alpha Thing],
   body: [The one thing alpha owns.]),
)
EOF
cat >"$SV/src/alpha/design.typ" <<'EOF'
#let title = [Alpha design]
#let body = [
  #section(title: "00 Foundation")[
    Alpha is built around the #term("term-alpha-thing") and nothing else.
  ]
]
EOF
assert_exit 1 "colocated layer files are mishomed" -- "$CHECK" "$SV"
assert_contains "mishomed layer artifact" "report flags the mishomed files"
assert_contains "src/alpha/CONTEXT.typ" "report names the colocated glossary"
assert_contains "src/alpha/design.typ" "report names the colocated design doc"

# --- Scenario (w): CONTEXT-MAP.md at repo root -> exit 1 ----------------------
# The map's declared home is docs/CONTEXT-MAP.md; a root-level map (the
# pre-v3 layout) is both mishomed and, with 2+ contexts, missing from its
# home — the loud migration signal.
SW="$TMP/w"
build_multi "$SW"
mv "$SW/docs/CONTEXT-MAP.md" "$SW/CONTEXT-MAP.md"
assert_exit 1 "root-level context map is mishomed" -- "$CHECK" "$SW"
assert_contains "mishomed layer artifact" "report flags the mishomed map"
assert_contains "missing context map" "report also flags the absent homed map"

# --- Scenario (x): staleness advisory fires past the threshold -> exit 0 ------
# Advisory, never a check: a repo that moved threshold+ commits since the
# layer last changed gets one advisory line and a clean exit. The threshold
# comes from the schema; a lowered-threshold schema copy keeps the fixture
# small.
SX="$TMP/x"
build_single "$SX"
git -C "$SX" init -q
git -C "$SX" -c user.email=t@t -c user.name=t add -A
git -C "$SX" -c user.email=t@t -c user.name=t commit -qm "layer"
for i in 1 2 3; do
  git -C "$SX" -c user.email=t@t -c user.name=t commit -qm "system move $i" --allow-empty
done
LOWERED="$TMP/schema-threshold-3.json"
python3 -c '
import json, sys
s = json.load(open(sys.argv[1]))
s["layer_layout"]["staleness_advisory"]["threshold_commits"] = 3
json.dump(s, open(sys.argv[2], "w"))' "$HERE/../schema/design-schema.json" "$LOWERED"
assert_exit 0 "staleness advisory keeps the exit clean" -- \
  env DESIGN_SCHEMA="$LOWERED" "$CHECK" "$SX"
assert_contains "advisory: 3 commit(s) since the design layer last changed" \
  "advisory names the commit count"

# --- Scenario (y): advisory silent under threshold / without the key ----------
SY="$TMP/y"
build_single "$SY"
git -C "$SY" init -q
git -C "$SY" -c user.email=t@t -c user.name=t add -A
git -C "$SY" -c user.email=t@t -c user.name=t commit -qm "layer"
git -C "$SY" -c user.email=t@t -c user.name=t commit -qm "one move" --allow-empty
assert_exit 0 "under-threshold repo stays clean" -- \
  env DESIGN_SCHEMA="$LOWERED" "$CHECK" "$SY"
assert_not_contains "advisory:" "no advisory under the threshold"
NOKEY="$TMP/schema-no-advisory.json"
python3 -c '
import json, sys
s = json.load(open(sys.argv[1]))
del s["layer_layout"]["staleness_advisory"]
json.dump(s, open(sys.argv[2], "w"))' "$HERE/../schema/design-schema.json" "$NOKEY"
assert_exit 0 "pre-advisory schema copy is tolerated" -- \
  env DESIGN_SCHEMA="$NOKEY" "$CHECK" "$SX"
assert_not_contains "advisory:" "no advisory without the schema key"

# --- Scenario (y2): the decision-citation advisory reads the UNCITED side -----
# The gate's other checks are referential — they prove a citation RESOLVES —
# so a decision nothing cites is invisible to every one of them. These cases
# assert the advisory sees what they cannot, and that it stays an advisory.
#
# The fixture adds two ADRs the design document never cites, one of which a
# THIRD ADR declares superseded. The advisory must report exactly one: the live
# uncited decision, never the dormant one.
SY2="$TMP/y2"
build_single "$SY2"
cat >"$SY2/docs/adr/0002-an-uncited-decision.md" <<'EOF'
# 0002 — An uncited decision

<a id="adr-0002"></a>

## Decision

Nothing in the design layer cites this.
EOF
cat >"$SY2/docs/adr/0003-a-superseded-decision.md" <<'EOF'
# 0003 — A superseded decision

<a id="adr-0003"></a>

## Decision

This one is dead, and its successor says so.
EOF
cat >"$SY2/docs/adr/0004-the-successor.md" <<'EOF'
# 0004 — The successor

<a id="adr-0004"></a>

Supersedes [ADR-0003](0003-a-superseded-decision.md#adr-0003) whole.

## Decision

The replacement rule.
EOF
# 0004 is itself uncited, so the live-uncited set is {0002, 0004} and 0003 is
# excluded. Asserting TWO rather than one is what proves the exclusion is doing
# work — a broken filter would report three.
assert_exit 0 "the citation advisory keeps the exit clean" -- \
  env DESIGN_SCHEMA="$HERE/../schema/design-schema.json" "$CHECK" "$SY2"
assert_contains "2 of 4 decision(s) are cited by no design document" \
  "the advisory counts only the LIVE uncited decisions"
assert_contains "ADR-0002" "the advisory names an uncited decision"
assert_not_contains "ADR-0003" \
  "a decision its successor supersedes is not reported as uncited"

# A layer that cites every live decision gets no advisory line at all. Without
# this case the advisory could be firing unconditionally and the case above
# would still pass.
SY3="$TMP/y3"
build_single "$SY3"
assert_exit 0 "a fully-cited layer stays clean" -- \
  env DESIGN_SCHEMA="$HERE/../schema/design-schema.json" "$CHECK" "$SY3"
assert_not_contains "cited by no design document" \
  "no citation advisory when every live decision is cited"

# Tolerate-absent: a schema copy predating the key skips the advisory rather
# than crashing on the missing entry.
NOCITE="$TMP/schema-no-citation-advisory.json"
python3 -c '
import json, sys
s = json.load(open(sys.argv[1]))
del s["layer_layout"]["decision_citation_advisory"]
json.dump(s, open(sys.argv[2], "w"))' \
  "$HERE/../schema/design-schema.json" "$NOCITE"
assert_exit 0 "pre-advisory schema copy is tolerated" -- \
  env DESIGN_SCHEMA="$NOCITE" "$CHECK" "$SY2"
assert_not_contains "cited by no design document" \
  "no citation advisory without the schema key"

# --- Scenario (z): mermaid click targets are design-ish links ----------------
# A `click NODE "dest"` inside a ```mermaid fence navigates like any link; a
# dangling one must fail even though it lives in a code fence (which the plain
# link extractor drops). A resolving click stays clean. Click extraction is a
# MARKDOWN mechanism, so it is asserted of the markdown layer artifact that
# carries diagrams — a design document authors its diagrams in Typst instead.
SZ="$TMP/z"
build_single "$SZ"
cat >"$SZ/docs/COVERAGE.md" <<'EOF'
# Coverage

```mermaid
graph TD
    A["drift"]
    click A "design/CONTEXT.typ#term-drift"
```
EOF
assert_exit 0 "resolving mermaid click target stays clean" -- "$CHECK" "$SZ"
assert_contains "layer-integrity OK" "resolving-click run stays clean"

SZ2="$TMP/z2"
build_single "$SZ2"
cat >"$SZ2/docs/COVERAGE.md" <<'EOF'
# Coverage

```mermaid
graph TD
    A["gone"]
    click A "../gone/design.typ"
```
EOF
assert_exit 1 "dangling mermaid click target is a violation" -- "$CHECK" "$SZ2"
assert_contains "../gone/design.typ" "click-target violation names the destination"

# --- Scenario (aa): an invariant carries no pointer to its enforcer ---------
# `script=` is gone. It named the mechanism holding a property, but resolution
# only ever proved a name existed — never that the named thing checked
# anything — and it had to be kept current by hand. Which check holds a
# property is the gate's own job to find, so the attribute was removed rather
# than made resolvable. `enforcement` stays as the honest label for the KIND of
# enforcement, and an invariant declaring it is legal with nothing else.
SAA="$TMP/aa"
build_single "$SAA"
cat >>"$SAA/docs/design/design.typ" <<'EOF'
#section(title: "02 Invariants")[
  #invariant(title: "Held by a mechanism", enforcement: "mechanism")[
    The property is checked; which check holds it is not declared here.
  ]
]
EOF
assert_exit 0 "an enforcement=mechanism invariant needs no enforcer pointer" \
  -- "$CHECK" "$SAA"

# --- Scenario (cov): COVERAGE.md's own citations resolve ----------------------
# The coverage map cites terms and design sections like any other entry point.
# It was once indexed but never link-checked, so an invented term anchor passed
# clean here while the identical break inside a design document failed — the
# silent hole the map exists to close. COVERAGE.md stays MARKDOWN, and its
# links now point at the Typst glossary.
SCOV="$TMP/cov"
build_single "$SCOV"
cat >"$SCOV/docs/COVERAGE.md" <<'EOF'
# Coverage

| Part | Status | Note |
| ---- | ------ | ---- |
| the engine | captured | Described as [drift](design/CONTEXT.typ#term-no-such-term). |
EOF
assert_exit 1 "a dangling term anchor in COVERAGE.md is a violation" -- "$CHECK" "$SCOV"
assert_contains "term-no-such-term" "the violation names the missing term"

# The same map citing a term that DOES exist resolves clean.
SCOVB="$TMP/covb"
build_single "$SCOVB"
cat >"$SCOVB/docs/COVERAGE.md" <<'EOF'
# Coverage

| Part | Status | Note |
| ---- | ------ | ---- |
| the engine | captured | Described as [drift](design/CONTEXT.typ#term-drift). |
EOF
assert_exit 0 "a resolving term anchor in COVERAGE.md is clean" -- "$CHECK" "$SCOVB"

# --- Scenario (adr-call): an ADR citation is a NUMBER -------------------------
# The Typst notation cites a decision as `#adr(N)`, resolved against the ADR
# filenames on disk, so a number naming no decision is caught at the citing
# line rather than surfacing as a dead link inside a rendered document nobody
# re-reads.
SADR="$TMP/adr-call"
build_single "$SADR"
cat >"$SADR/docs/design/design.typ" <<'EOF'
#let title = [Design]
#let body = [
  #section(title: "00 Foundation")[
    The ledger holds an argument that was never written, #adr(999).
  ]
]
EOF
assert_exit 1 "adr(N) naming no ADR is a violation" -- "$CHECK" "$SADR"
assert_contains "dangling ADR citation" "report flags the dangling ADR call"
assert_contains "adr(999)" "report names the offending ADR number"

# --- A TERM AND A CONTEXT CITATION RESOLVE, exactly as an ADR citation does ---
# The ADR call was enforced and the other two notations were not, because a
# markdown citation is a LINK that the schema's marker list recognises while a
# Typst citation is a CALL carrying a bare name that matches no marker. Every
# term() and ctx() therefore fell out of the link check through the branch
# that drops a non-design-ish destination: measured on a real layer, 91 ADR
# citations enforced against 433 term and 46 context citations checked by
# nothing, with an invented slug passing the full gate green.
STYPTERM="$TMP/typst-dangling-term"
build_single "$STYPTERM"
cat >"$STYPTERM/docs/design/design.typ" <<'EOF'
#let title = [Design]
#let body = [
  #section(title: "00 Foundation")[
    The system tracks #term("term-never-declared") between the artifacts.
  ]
]
EOF
assert_exit 1 "term() naming no declared term is a violation" -- "$CHECK" "$STYPTERM"
assert_contains "dangling term citation" "report flags the dangling term call"
assert_contains "term-never-declared" "report names the offending slug"

STYPCTX="$TMP/typst-dangling-ctx"
build_multi "$STYPCTX"
cat >"$STYPCTX/docs/design/alpha/design.typ" <<'EOF'
#let title = [Alpha design]
#let body = [
  #section(title: "00 Foundation")[
    Alpha leans on #ctx("no-such-context") for the rest of its behavior.
  ]
]
EOF
assert_exit 1 "ctx() naming no context is a violation" -- "$CHECK" "$STYPCTX"
assert_contains "dangling context citation" "report flags the dangling context call"
assert_contains "no-such-context" "report names the offending context"

# A RESOLVING citation of each kind stays clean, so the check is proved to
# discriminate rather than to reject every citation it sees.
STYPOK="$TMP/typst-resolving-cites"
build_multi "$STYPOK"
assert_exit 0 "resolving term() and ctx() citations are clean" -- "$CHECK" "$STYPOK"
# THE COUNT IS REPORTED, which is what makes a vacuous pass visible. The same
# clean line was printed whether the check resolved every reference or none.
assert_contains "resolved" "the summary reports what the check actually matched"
assert_contains "term citations" "the summary counts the term citations resolved"
assert_contains "context citations" "the summary counts the context citations resolved"
assert_contains "root context index" "the summary counts the contexts the root indexes"

# --- Scenario (multi): the three markdown-shaped checks stay quiet ------------
# Three checks were written when markdown was the only notation, and each
# asserted a MARKDOWN BASENAME or a MARKDOWN REFERENCE FORM. Against a
# well-formed Typst layer all three fired, and every one named a file the
# author never had or a link the notation does not use — the shape that trains
# a reader to ignore the checker. The multi fixture is well-formed and must be
# clean; the assertions below name each of the three by its message.
STYPM="$TMP/typst-multi"
build_multi "$STYPM"
assert_exit 0 "clean multi-context Typst layer" -- "$CHECK" "$STYPM"
# The root is design.typ; looking only for design.md reports it absent.
assert_not_contains "missing root design doc" "a Typst root is found at its own basename"
# The map indexes both glossaries, at the basename the notation uses.
assert_not_contains "unmapped glossary" "a map linking CONTEXT.typ maps its contexts"
# A repeated call line is syntax, not a restated fact.
assert_not_contains "duplicate prose" "a repeated call line is not a duplicate"
# The root names its contexts by call, and both are named.
assert_not_contains "unindexed domain design doc" "a root naming every context is clean"

# --- Scenario (md): a layer still authored in markdown is REFUSED -> exit 2 ---
# Markdown authoring was removed, so every check reads a notation these files
# are not in: the indexer would find zero terms, zero citations and zero
# sections, and each check would report clean over an empty set. That is the
# vacuity the gate's own anti-vacuity guard exists to prevent, so the condition
# is caught by name rather than downstream where it reads as a passing layer.
SMD="$TMP/md-only"
mkdir -p "$SMD/docs/design" "$SMD/docs/adr"
cat >"$SMD/docs/design/CONTEXT.md" <<'EOF'
# Glossary

### Drift {#term-drift}

The gap between the design layer and the implementation.
EOF
cat >"$SMD/docs/design/design.md" <<'EOF'
# Design

## 00 Foundation

The system tracks [drift](CONTEXT.md#term-drift) between artifacts.
EOF
assert_exit 2 "a markdown-authored layer is refused" -- "$CHECK" "$SMD"
assert_contains "authored in Markdown" "report says the layer is markdown-authored"
assert_contains "framework now authors Typst" "report names the notation that replaced it"
assert_contains "markdown: docs/design/design.md" "report names the markdown design doc"
assert_contains "markdown: docs/design/CONTEXT.md" "report names the markdown glossary"
assert_contains "migration 0008" "report points at the migration"
# A refusal is an ERROR, never a violation report: no check ran, so nothing may
# read as having been checked.
assert_not_contains "layer-integrity OK" "a refused layer prints no OK summary"

# A HALF-MIGRATED layer hits the same refusal. Every check would otherwise run
# against whichever half it discovered, report clean, and say nothing about the
# other — and a half-migrated layer is exactly when that arises.
SMIX="$TMP/md-mixed"
build_single "$SMIX"
mkdir -p "$SMIX/docs/design/alpha"
echo "# a stray markdown context" >"$SMIX/docs/design/alpha/design.md"
assert_exit 2 "a half-migrated markdown/Typst layer is refused" -- "$CHECK" "$SMIX"
assert_contains "authored in Markdown" "the half-migrated layer hits the same refusal"
assert_contains "docs/design/alpha/design.md" "report names the markdown leftover"

# A markdown CONTEXT.md alone — the glossary half of the migration — is refused
# on its own, so neither half can be left behind unnoticed.
SMIX2="$TMP/md-mixed-glossary"
build_single "$SMIX2"
mkdir -p "$SMIX2/docs/design/beta"
cat >"$SMIX2/docs/design/beta/CONTEXT.md" <<'EOF'
# Beta

### Beta Thing {#term-beta-thing}

The one thing beta owns.
EOF
assert_exit 2 "a leftover markdown glossary is refused" -- "$CHECK" "$SMIX2"
assert_contains "docs/design/beta/CONTEXT.md" "report names the markdown glossary leftover"

# --- Scenario (instr): host README.md / AGENTS.md point into the layer -------
# A host keeps instruction files beside its code that name design sections,
# ADRs and pending entries. Each pointer rots like a coverage row, so check 9
# resolves every link that lands under the layer or the ADR directory and every
# bold title in a README's "Designed, not built" list — passing and failing
# cases for each rule, plus the scope rules: docs/ keeps its own handling,
# symlinks are read once, ignored and vendored trees never enter.
#
# build_instr <root> -- build_single plus a pending ledger, a superseding ADR,
# and one clean README.md + AGENTS.md pair under src/billing/.
build_instr() {
  local root="$1"
  build_single "$root"
  cat >"$root/docs/design/design.typ" <<'EOF'
#let title = [Design]
#let body = [
  #section(title: "Foundation")[
    The system tracks #term("term-drift") between the layer and the system.
    The ledger holds the argument, #adr(1).
  ]
  #pending-ledger(
    pending-entry(
      title: "Refunds reach the \"ledger\"",
      kind: "build",
      since: "2026-08-16",
      adr: [#adr(1)],
    )[Designed, not built.],
    pending-entry(kind: "ruling", since: "2026-08-20", title: "Who owns a refund")[],
  )
  #section(
    title: "Billing",
  )[
    Billing sends invoices.
  ]
]
EOF
  cat >"$root/docs/adr/0002-the-successor.md" <<'EOF'
# 0002 — The successor

<a id="adr-0002"></a>

Supersedes [ADR-0001](0001-first-decision.md#adr-0001) whole.
EOF
  mkdir -p "$root/src/billing"
  cat >"$root/src/billing/README.md" <<'EOF'
# billing

Governed by [§ Billing](../../docs/design/design.typ#billing) and
[ADR-0002](../../docs/adr/0002-the-successor.md); vocabulary in
[drift](../../docs/design/CONTEXT.typ#term-drift); the rendered
[layer](../../docs/design/design-layer.pdf). Outside the layer, and so out of
scope: [notes](../../notes/missing.md), [spec](https://example.com/spec).

## Designed, not built

- **Refunds reach the "ledger"** — not started.
  Continuation lines and nested items are not entries:
  - a nested remark
- **Who owns a refund** (ruling).

```md
- an example inside a fence is not an item
```

## Verification

- `make test`
EOF
  cat >"$root/src/billing/AGENTS.md" <<'EOF'
# billing: local rules

Read [README.md](README.md) and [§ Foundation](/docs/design/design.typ#foundation).
EOF
}

SIN="$TMP/instr-clean"
build_instr "$SIN"
assert_exit 0 "instruction files that resolve pass" -- "$CHECK" "$SIN"
assert_contains "2 instruction files" "both instruction files are scanned"
assert_contains "5 instruction links resolved" \
  "only the links into the layer are resolved"
assert_contains "2 pending titles" "both pending titles are checked"
assert_not_contains "advisory: src/" "a link to a live ADR raises no advisory"

# Rule 1: a design-source fragment names a rendered section id.
SIN1="$TMP/instr-section"
build_instr "$SIN1"
sed -i.bak 's|design.typ#billing|design.typ#invoicing|' "$SIN1/src/billing/README.md"
assert_exit 1 "a README naming a renamed section fails" -- "$CHECK" "$SIN1"
assert_contains 'src/billing/README.md:3: dangling section anchor: no heading renders id "invoicing"' \
  "the violation names the README, its line, and the missing id"

# Rule 2: an ADR link opens an existing ADR; a superseded one is an advisory.
SIN2="$TMP/instr-adr"
build_instr "$SIN2"
sed -i.bak 's|0002-the-successor.md|0007-never-written.md|' "$SIN2/src/billing/README.md"
assert_exit 1 "a README linking a missing ADR fails" -- "$CHECK" "$SIN2"
assert_contains "src/billing/README.md:4: dangling link: target not found: ../../docs/adr/0007-never-written.md" \
  "the missing ADR is named with its line"
SIN3="$TMP/instr-superseded"
build_instr "$SIN3"
sed -i.bak 's|0002-the-successor.md|0001-first-decision.md|' "$SIN3/src/billing/README.md"
assert_exit 0 "a link to a superseded ADR keeps the exit clean" -- "$CHECK" "$SIN3"
assert_contains "advisory: src/billing/README.md:4: links ADR-0001, which ADR-0002 supersedes" \
  "a superseded ADR is named with its successor"

# Rule 3: a bold pending title names a pending entry; an item without one fails.
SIN4="$TMP/instr-pending"
build_instr "$SIN4"
sed -i.bak 's|\*\*Who owns a refund\*\*|**Who owns a chargeback**|' "$SIN4/src/billing/README.md"
assert_exit 1 "a README naming an unknown pending entry fails" -- "$CHECK" "$SIN4"
assert_contains 'src/billing/README.md:14: unknown pending entry: "Who owns a chargeback"' \
  "the unknown title is named with its line"
SIN5="$TMP/instr-unreadable"
build_instr "$SIN5"
sed -i.bak 's|^- \*\*Who owns a refund\*\* (ruling).|- "Who owns a refund" (ruling).|' \
  "$SIN5/src/billing/README.md"
assert_exit 1 "a pending item without a bold title fails" -- "$CHECK" "$SIN5"
assert_contains "src/billing/README.md:14: unreadable pending item" \
  "the unreadable item is named with its line"
# A README with no such heading names nothing and is not asked to.
SIN6="$TMP/instr-no-heading"
build_instr "$SIN6"
sed -i.bak 's|^## Designed, not built|## Roadmap|' "$SIN6/src/billing/README.md"
sed -i.bak 's|^- "|- |' "$SIN6/src/billing/README.md"
printf -- '- Free-form roadmap text.\n' >>"$SIN6/src/billing/README.md"
assert_exit 0 "a README without the pending heading is not read for titles" -- "$CHECK" "$SIN6"
assert_not_contains "pending titles" "no pending title is counted without the heading"

# Rule 4: any other link into the layer must open an existing file.
SIN7="$TMP/instr-other"
build_instr "$SIN7"
printf 'See [the diagram](../../docs/design/figures/billing.svg).\n' \
  >>"$SIN7/src/billing/AGENTS.md"
assert_exit 1 "a README linking a missing layer file fails" -- "$CHECK" "$SIN7"
assert_contains "src/billing/AGENTS.md:4: dangling link: target not found: ../../docs/design/figures/billing.svg" \
  "the missing layer file is named with its line"

# Scope: docs/ keeps its existing handling, a symlink is read once at its real
# path, and ignored or vendored trees never enter.
SIN8="$TMP/instr-scope"
build_instr "$SIN8"
printf 'A [broken](design/design.typ#nowhere) docs README.\n' >"$SIN8/docs/README.md"
mkdir -p "$SIN8/vendor/lib" "$SIN8/node_modules/pkg" "$SIN8/build" "$SIN8/notes"
for d in vendor/lib node_modules/pkg build; do
  printf '[x](../../docs/design/design.typ#nowhere)\n' >"$SIN8/$d/README.md"
done
printf '[x](../docs/design/design.typ#nowhere)\n' >"$SIN8/notes/broken.md"
mkdir -p "$SIN8/src/linked"
ln -s ../../notes/broken.md "$SIN8/src/linked/AGENTS.md"
ln -s AGENTS.md "$SIN8/src/billing/CLAUDE.md"
(
  cd "$SIN8"
  git init -q .
  printf 'vendor/\nnode_modules/\nbuild/\n' >.gitignore
  git add -A
)
assert_exit 0 "docs/, symlinks, and ignored trees are out of scope (git)" -- "$CHECK" "$SIN8"
assert_contains "2 instruction files" "only the real, unignored instruction files are scanned"
rm -rf "$SIN8/.git" "$SIN8/vendor"
assert_exit 0 "the non-git walk prunes vendored and build trees" -- "$CHECK" "$SIN8"
assert_contains "2 instruction files" "the walk scans the same two files"

# Tolerate-absent: a schema copy without instruction_files skips check 9.
NOINSTR="$TMP/schema-no-instruction-files.json"
python3 -c '
import json, sys
s = json.load(open(sys.argv[1]))
del s["layer_layout"]["instruction_files"]
json.dump(s, open(sys.argv[2], "w"))' \
  "$HERE/../schema/design-schema.json" "$NOINSTR"
assert_exit 0 "a pre-instruction-files schema copy skips the check" -- \
  env DESIGN_SCHEMA="$NOINSTR" "$CHECK" "$SIN1"
assert_not_contains "instruction files" "no instruction file is scanned without the key"

# --- Scenario (perf): a run finishes well under a wall-clock ceiling ----------
# The parse-once invariant: the checker reads each layer file ONCE into an
# index and answers every check as a lookup against it. The shape it replaced
# spawned a fresh python interpreter per regex match and re-read each target
# file per reference into it, which cost tens of seconds on a real layer. The
# ceiling is deliberately generous — far above real cost on slow CI hardware,
# far below the cost of a return to per-match spawning.
CEILING=10
SPERF="$TMP/perf"
build_multi "$SPERF"
perf_start=$(date +%s)
assert_exit 0 "parse-once run stays clean" -- "$CHECK" "$SPERF"
perf_elapsed=$(($(date +%s) - perf_start))
if [ "$perf_elapsed" -lt "$CEILING" ]; then
  echo "PASS: run completes under the ${CEILING}s ceiling (${perf_elapsed}s)"
  pass=$((pass + 1))
else
  echo "FAIL: run took ${perf_elapsed}s, over the ${CEILING}s parse-once ceiling"
  fail=$((fail + 1))
fi

# --- Scenario (rr): design-check derives the REPO from the LAYER --------------
#
# THE FOOTGUN THIS PINS. layer-integrity takes a REPO root — it walks a whole
# repo to find every layer artifact and ADR — while `design-check` is called
# with a LAYER root. The wrapper therefore has to derive one from the other,
# and it used to do that by walking two directories up, on the convention that
# a layer sits at <repo>/docs/design.
#
# That guess fails SILENTLY, which is what makes it worth a test. `cd
# "$layer_root/../.."` succeeds for almost any path, so it never falls through
# to an error: a layer that does not sit exactly two levels below its repo
# resolves to whatever directory happens to be two up — the repo's PARENT, a
# sibling checkout, or a tree holding no layer at all. Checking an out-of-tree
# layer then reported on a repo the caller never named, and the layer they DID
# name was never read. That is a false negative: a clean report over an
# unexamined layer.
#
# The fixture makes the two derivations disagree DECISIVELY rather than merely
# differ. The out-of-tree layer sits one level below its own repo, and that
# repo is checked out inside a host repo that GITIGNORES the directory holding
# it. So the old derivation lands on the host's ignored `vendor/`, where the
# discovery walk prunes the very layer it was asked about and reports "no
# design layer"; the correct derivation lands on the layer's own repo and finds
# the violation that is really there.
RR="$TMP/repo-root-derivation"
mkdir -p "$RR/host/vendor/theirs/design" "$RR/host/docs/design"

# the HOST repo: its own clean layer, and vendor/ ignored
(
  cd "$RR/host"
  git init -q .
  echo "vendor/" >.gitignore
  cat >docs/design/design.typ <<'EOF'
#context-doc(title: "Host")
EOF
  git add -A
  git commit -qm init
) >/dev/null 2>&1

# THEIR repo, checked out under the host's ignored vendor/, layer one level
# down, carrying a real dangling-link violation
(
  cd "$RR/host/vendor/theirs"
  git init -q .
  cat >design/design.typ <<'EOF'
#link("../adr/0099-absent.md")[ADR-0099]
EOF
  git add -A
  git commit -qm init
) >/dev/null 2>&1

RR_LAYER="$RR/host/vendor/theirs/design"
# the OLD rule: blindly two levels up from the layer
RR_OLD="$(cd "$RR_LAYER/../.." && pwd)"
# the NEW rule: the layer's own enclosing git repo
RR_NEW="$(git -C "$RR_LAYER" rev-parse --show-toplevel)"

if [ "$RR_OLD" != "$RR_NEW" ]; then
  echo "PASS: the two repo-root derivations disagree on this layout ($RR_OLD vs $RR_NEW)"
  pass=$((pass + 1))
else
  echo "FAIL: fixture does not separate the derivations -- both gave $RR_OLD"
  fail=$((fail + 1))
fi

# The old derivation checks the WRONG tree, and says so as an error about a
# directory the caller never named — the layer they asked about goes unread.
assert_exit 2 "the two-levels-up derivation lands on a tree with no layer" -- \
  "$CHECK" "$RR_OLD"
assert_contains "no design layer" \
  "the wrong root reports 'no design layer' over the layer it was meant to check"

# The layer-derived root reads the layer that was actually named, and finds the
# violation that is genuinely in it.
assert_exit 1 "the layer-derived repo root checks the named layer" -- \
  "$CHECK" "$RR_NEW"
assert_contains "0099-absent.md" \
  "the correct root reports the named layer's own dangling link"

# --- Scenario (nested): exact nested projects through public design-check -----
# The composite gate receives the OUTER layer root and a repo root. Each
# --nested-project value is a repo-relative project directory whose own layer
# lives at <project>/docs/design. The outer integrity pass must omit exactly
# that canonical project subtree, then the same invocation must run all three
# checks against the nested project independently.
if [ -n "${DESIGN_CHECK_APP:-}" ] && [ -n "${DESIGN_RENDER_APP:-}" ]; then
  NC="$TMP/nested-current"
  build_public_layer "$NC"
  render_public_layer "$NC"
  export DESIGN_LIB_DIR="$NC/docs/design/.render"
  assert_exit 0 "public design-check keeps current no-option behavior" -- \
    "$DESIGN_CHECK_APP" "$NC/docs/design" "$NC"

  NP="$TMP/nested-projects"
  build_public_layer "$NP"
  build_public_layer "$NP/projects/one"
  render_public_layer "$NP"
  render_public_layer "$NP/projects/one"
  export DESIGN_LIB_DIR="$NP/docs/design/.render"

  assert_exit 0 "an exact nested project passes both integrity scopes" -- \
    "$DESIGN_CHECK_APP" "$NP/docs/design" "$NP" \
    --nested-project projects/one
  assert_count_at_least "layer-integrity OK" 2 \
    "nested invocation reports independent outer and nested integrity passes"
  assert_count_at_least "token-coverage: OK" 2 \
    "nested invocation runs token coverage for outer and nested layer roots"
  assert_contains "projects/one/docs/design/design-layer.pdf is fresh" \
    "nested invocation runs aggregate freshness at the nested layer root"

  # Freshness is checked before integrity, so the nested stale artifact must be
  # named and must not be repaired as a side effect of the check.
  printf '\n%% nested-stale-marker\n' >>"$NP/projects/one/docs/design/design-layer.pdf"
  assert_exit 1 "a stale nested PDF fails the composite gate" -- \
    "$DESIGN_CHECK_APP" "$NP/docs/design" "$NP" \
    --nested-project projects/one
  assert_contains "projects/one/docs/design/design-layer.pdf is stale" \
    "stale nested PDF is reported at the nested path"
  render_public_layer "$NP/projects/one"

  # A broken term anchor is rendered into a fresh nested PDF, so this failure
  # proves the nested integrity pass ran rather than being masked by freshness.
  cat >"$NP/projects/one/docs/design/CONTEXT.typ" <<'EOF'
#let terms = (
  (slug: "term-present", title: [Present], body: [A present term.]),
)
EOF
  cat >"$NP/projects/one/docs/design/design.typ" <<'EOF'
#let title = [Public test layer]
#let index_only = true
#let body = [A broken #link("CONTEXT.typ#term-missing")[term] link.]
EOF
  render_public_layer "$NP/projects/one"
  assert_exit 1 "a broken nested term link fails nested integrity" -- \
    "$DESIGN_CHECK_APP" "$NP/docs/design" "$NP" \
    --nested-project projects/one
  assert_contains "term-missing" \
    "nested integrity reports the broken term anchor"

  # An unrelated layer artifact remains in the outer scan. The allowlist is an
  # exact subtree exclusion, not a generic host-layer exclusion.
  NU="$TMP/nested-unrelated"
  build_public_layer "$NU"
  build_public_layer "$NU/projects/one"
  render_public_layer "$NU"
  render_public_layer "$NU/projects/one"
  export DESIGN_LIB_DIR="$NU/docs/design/.render"
  mkdir -p "$NU/unrelated"
  cat >"$NU/unrelated/design.typ" <<'EOF'
#let title = [Unrelated stray]
#let body = [This layer is outside every declared home.]
EOF
  assert_exit 1 "an unrelated mishomed layer still fails with an allowlist" -- \
    "$DESIGN_CHECK_APP" "$NU/docs/design" "$NU" \
    --nested-project projects/one
  assert_contains "unrelated/design.typ" \
    "the outer scan reports the unrelated mishomed layer"

  # Invalid values are usage errors, not empty scopes or silently ignored
  # exclusions. Cover lexical escapes, shell glob syntax, missing/non-directory
  # paths, canonical symlink escapes, duplicates, and repo-root itself.
  nested_external="$TMP/nested-external"
  mkdir -p "$nested_external" "$NP/projects/empty"
  printf 'not a directory\n' >"$NP/not-a-directory"
  ln -s "$nested_external" "$NP/projects/escape"
  assert_exit 2 "an empty nested project value fails loud" -- \
    "$DESIGN_CHECK_APP" "$NP/docs/design" "$NP" --nested-project ""
  assert_contains "nested project" "empty nested project error names the option"
  assert_exit 2 "a glob nested project value fails loud" -- \
    "$DESIGN_CHECK_APP" "$NP/docs/design" "$NP" --nested-project 'projects/*'
  assert_exit 2 "a parent escape nested project value fails loud" -- \
    "$DESIGN_CHECK_APP" "$NP/docs/design" "$NP" --nested-project '../outside'
  assert_exit 2 "an absolute nested project value fails loud" -- \
    "$DESIGN_CHECK_APP" "$NP/docs/design" "$NP" --nested-project "$NP"
  assert_exit 2 "a missing nested project value fails loud" -- \
    "$DESIGN_CHECK_APP" "$NP/docs/design" "$NP" \
    --nested-project projects/missing
  assert_exit 2 "a non-directory nested project value fails loud" -- \
    "$DESIGN_CHECK_APP" "$NP/docs/design" "$NP" --nested-project not-a-directory
  assert_exit 2 "a symlink escape nested project value fails loud" -- \
    "$DESIGN_CHECK_APP" "$NP/docs/design" "$NP" --nested-project projects/escape
  assert_exit 2 "the repo root is not a nested project" -- \
    "$DESIGN_CHECK_APP" "$NP/docs/design" "$NP" --nested-project .
  assert_exit 2 "a nested project missing docs/design fails loud" -- \
    "$DESIGN_CHECK_APP" "$NP/docs/design" "$NP" --nested-project projects/empty
  assert_exit 2 "a duplicate nested project value fails loud" -- \
    "$DESIGN_CHECK_APP" "$NP/docs/design" "$NP" \
    --nested-project projects/one --nested-project projects/one
else
  echo "NOTE: public nested-project scenarios require DESIGN_CHECK_APP and DESIGN_RENDER_APP"
fi

# --- Summary ------------------------------------------------------------------
echo
echo "----------------------------------------"
echo "PASS: $pass  FAIL: $fail"
if [ "$fail" -ne 0 ]; then
  echo "SELF-TEST FAILED"
  exit 1
fi
echo "SELF-TEST PASSED"
