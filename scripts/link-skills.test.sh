#!/usr/bin/env bash
# The skills app, entered through the public wrapper: what it links, what it
# must leave alone, and when the dev shell's form of it writes nothing.
set -euo pipefail

APP="${DESIGN_SKILLS_APP:-}"
if [ -z "$APP" ]; then
  echo "link-skills: error: DESIGN_SKILLS_APP is not set (run through the dev shell)" >&2
  exit 2
fi
unset DESIGN_SKILLS_DIR
# A commit hook exports the repository it runs for. With it, the `git init` of a
# fixture would rewrite that repository's own config.
unset GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_CONFIG GIT_CONFIG_PARAMETERS
unset GIT_CONFIG_COUNT GIT_OBJECT_DIRECTORY GIT_DIR GIT_WORK_TREE
unset GIT_IMPLICIT_WORK_TREE GIT_GRAFT_FILE GIT_INDEX_FILE
unset GIT_NO_REPLACE_OBJECTS GIT_REPLACE_REF_BASE GIT_PREFIX
unset GIT_SHALLOW_FILE GIT_COMMON_DIR

HERE="$(cd "$(dirname "$0")/.." && pwd -P)"
WORK="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$WORK"' EXIT
PASS=0
FAIL=0
SKILLS="design-document-syntax document-design"
STALE=/nix/store/00000000000000000000000000000000-design-layer-skills

# A stand-in for nix-store, so the test registers no roots on this machine and
# can see what would have been registered.
mkdir "$WORK/bin"
cat >"$WORK/bin/nix-store" <<'EOF'
#!/bin/sh
echo "$*" >>"$ROOTS_LOG"
EOF
chmod +x "$WORK/bin/nix-store"
export ROOTS_LOG="$WORK/roots" PATH="$WORK/bin:$PATH"
: >"$ROOTS_LOG"

ok() {
  local name="$1"
  shift
  if "$@"; then
    PASS=$((PASS + 1))
    echo "  ok   $name"
  else
    FAIL=$((FAIL + 1))
    echo "  FAIL $name" >&2
    sed 's/^/       /' "$WORK/log" >&2 || true
  fi
}
no() { ! "$@"; }
# run <expected exit> <args...>
run() {
  local want="$1" got=0
  shift
  "$APP" "$@" >"$WORK/log" 2>&1 || got=$?
  [ "$got" = "$want" ]
}
said() { grep -qF -- "$1" "$WORK/log"; }
project() {
  rm -rf "$WORK/p"
  mkdir "$WORK/p"
  git -C "$WORK/p" init -q
}
ignore_all() {
  for s in $SKILLS; do
    printf '/.agents/skills/%s\n/.claude/skills/%s\n' "$s" "$s"
  done >"$WORK/p/.gitignore"
}
linked() {
  local s
  for s in $SKILLS; do
    [ "$(readlink "$WORK/p/.claude/skills/$s")" = "../../.agents/skills/$s" ] || return 1
    case "$(readlink "$WORK/p/.agents/skills/$s")" in
    /nix/store/*-design-layer-skills/"$s") ;;
    *) return 1 ;;
    esac
    cmp -s "$HERE/.agents/skills/$s/SKILL.md" "$WORK/p/.claude/skills/$s/SKILL.md" || return 1
  done
}
untouched() { [ ! -e "$WORK/p/.agents" ] && [ ! -e "$WORK/p/.claude" ]; }

echo "== linking"
project
ok "the app links into a project" run 0 "$WORK/p"
ok "each entry holds the skill of this source tree" linked
ok "the ignore rules to add are named" said "/.claude/skills/document-design"
# The skills link to each other with `../`, which the system resolves from the
# real folder and not from the link.
ok "a link from one skill to the other resolves" \
  test -f "$WORK/p/.agents/skills/document-design/../design-document-syntax/SKILL.md"
ok "no folder contract of this repository travels along" \
  no test -e "$WORK/p/.agents/skills/document-design/../AGENTS.md"
ok "each entry in .agents is registered against garbage collection" \
  test "$(grep -c -- "--add-root $WORK/p/.agents/skills/" "$ROOTS_LOG")" = 2
: >"$ROOTS_LOG"
ok "a second run succeeds" run 0 "$WORK/p"
ok "a second run changes nothing" no said "linked"
ok "a second run registers nothing" no test -s "$ROOTS_LOG"
ok "a subdirectory's run links at the top of its work tree" bash -c \
  "mkdir -p '$WORK/p/src' && rm -r '$WORK/p/.agents' && cd '$WORK/p/src' && '$APP' 2>/dev/null"
ok "and there it is whole" linked

echo "== a new version"
for s in $SKILLS; do ln -sfn "$STALE/$s" "$WORK/p/.agents/skills/$s"; done
ln -s "$STALE/retired" "$WORK/p/.agents/skills/retired"
ln -s ../../.agents/skills/retired "$WORK/p/.claude/skills/retired"
ok "links to another version are replaced" run 0 "$WORK/p"
ok "and lead to this one" linked
ok "a skill that is gone leaves no entry in .agents" no test -L "$WORK/p/.agents/skills/retired"
ok "nor in .claude" no test -L "$WORK/p/.claude/skills/retired"

echo "== what belongs to the project"
project
mkdir -p "$WORK/p/.agents/skills/document-design" "$WORK/p/.agents/skills/own" "$WORK/p/.claude/skills"
echo mine >"$WORK/p/.agents/skills/document-design/SKILL.md"
ln -s ../../.agents/skills/own "$WORK/p/.claude/skills/own"
ln -s /elsewhere "$WORK/p/.claude/skills/design-document-syntax"
ok "an entry of the project's own is reported" run 1 "$WORK/p"
ok "by its name" said "left .agents/skills/document-design alone"
ok "and keeps its content" grep -qx mine "$WORK/p/.agents/skills/document-design/SKILL.md"
ok "a link that leads elsewhere is kept" \
  test "$(readlink "$WORK/p/.claude/skills/design-document-syntax")" = /elsewhere
ok "the project's other skills are kept" test -e "$WORK/p/.claude/skills/own"

project
mkdir -p "$WORK/p/.agents/skills" "$WORK/p/.claude"
ln -s ../.agents/skills "$WORK/p/.claude/skills"
ok "a project whose two folders are one is linked once" run 0 "$WORK/p"
ok "with no entry that leads to itself" test -f "$WORK/p/.claude/skills/document-design/SKILL.md"

project
mkdir "$WORK/outside" "$WORK/p/.agents"
ln -s "$WORK/outside" "$WORK/p/.agents/skills"
ok "a folder that leads out of the project is refused" run 1 "$WORK/p"
ok "and nothing is written there" test -z "$(ls -A "$WORK/outside")"

echo "== the pin decides"
project
mkdir -p "$WORK/copy"
cp -RL "$HERE/.agents/skills/." "$WORK/copy"
ok "a directory named in the environment is not taken" \
  env DESIGN_SKILLS_DIR="$WORK/copy" "$APP" "$WORK/p"
ok "and the pinned skills are linked" linked

echo "== the dev shell's form"
project
ok "a project that does not ignore the entries is not an error" run 0 "$WORK/p" --if-ignored
ok "but is told why" said "git does not ignore"
ok "and nothing is written" untouched
ignore_all
ok "a project that ignores them succeeds" run 0 "$WORK/p" --if-ignored
ok "and is linked" linked
ok "git sees nothing new but the ignore rules" \
  test "$(git -C "$WORK/p" status --porcelain)" = "?? .gitignore"
rm -r "$WORK/p/.agents" "$WORK/p/.claude"
sed -i.bak '/claude.*document-design/d' "$WORK/p/.gitignore" && rm "$WORK/p/.gitignore.bak"
ok "one missing rule is enough to link nothing" run 0 "$WORK/p" --if-ignored
ok "and only it is named" said "ignore .claude/skills/document-design"
ok "and nothing is written then either" untouched
# A commit hook exports the repository it runs for.
ignore_all
git init -q "$WORK/other"
ok "the project is judged by its own rules inside another's hook" \
  env GIT_DIR="$WORK/other/.git" "$APP" "$WORK/p" --if-ignored
ok "and is linked there" linked

echo "== usage"
ok "an unknown option is refused" run 2 --force
ok "a missing project is refused" run 2 "$WORK/none"

echo
echo "link-skills: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
