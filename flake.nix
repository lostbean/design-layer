{
  description = "The design-layer gate — renderer, schema, and the checks that decide pass/fail on a design layer";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.11";

    flake-utils.url = "github:numtide/flake-utils";

    treefmt-nix.url = "github:numtide/treefmt-nix";
    treefmt-nix.inputs.nixpkgs.follows = "nixpkgs";

  };

  outputs =
    {
      nixpkgs,
      flake-utils,
      treefmt-nix,
      ...
    }:
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        inherit (pkgs.lib) fileset;
        snips = pkgs.callPackage ./nix/snips.nix { };

        rendererSources = [
          (fileset.fileFilter (file: file.hasExt "typ") ./lib)
          ./schema/design-schema.json
        ];

        # The renderer: the typst binary together with a VENDORED,
        # version-exact package set — every direct and transitive package
        # pinned and present offline, so a render resolves nothing at run time
        # and gives the same result in CI, in a sandbox, and on a laptop.
        # Transitive deps do not resolve on their own: a package importing
        # @preview/oxifmt:0.2.1 needs that exact version listed, or the
        # renderer reaches for the network mid-compile.
        renderer = pkgs.typst.withPackages (
          ps: with ps; [
            cmarker # the markdown bridge
            diagraph # graphviz, as wasm — automatic graph layout
            chronos # sequence diagrams
            finite # state machines
            cetz # the drawing language a native figure may use
            cetz-plot # plots
            fletcher # node-and-edge diagrams, laid out automatically
            lilaq # plots
            showybox # framed blocks
            gentle-clues # admonitions
            codly # code blocks
            timeliney # the pending ledger's time axis
            # Two oxifmt versions, because two cetz versions are in the tree and
            # they disagree. `cetz` here is 0.4.2, which imports oxifmt 1.0.0;
            # `fletcher` pins cetz 0.3.4 internally, which imports oxifmt
            # EXACTLY 0.2.1. withPackages resolves a transitive closure, but
            # measured directly it does NOT carry that second oxifmt: with
            # fletcher alone and the package cache pointed at a nonexistent
            # path, the compile fails on a missing @preview/oxifmt:0.2.1. Both
            # are listed so the render resolves nothing at run time.
            oxifmt_0_2_1
            oxifmt
            tidy
          ]
        );

        # Every supplied Typst command uses this policy wrapper. Embedded fonts
        # are the stable font source; host font paths and the embedded-font
        # opt-out are removed before the pinned renderer runs. The CLI option
        # that adds an explicit font directory is rejected at this seam.
        typstRenderer = pkgs.writeShellApplication {
          name = "typst";
          runtimeInputs = [ renderer ];
          text = ''
            for arg in "$@"; do
              case "$arg" in
                --font-path|--font-path=*)
                  echo "typst: error: --font-path is not permitted by the design renderer policy" >&2
                  exit 2
                  ;;
                --ignore-embedded-fonts|--ignore-embedded-fonts=*)
                  echo "typst: error: embedded fonts are required by the design renderer policy" >&2
                  exit 2
                  ;;
              esac
            done
            unset TYPST_FONT_PATHS
            unset TYPST_IGNORE_EMBEDDED_FONTS
            export TYPST_IGNORE_SYSTEM_FONTS=true
            exec ${renderer}/bin/typst "$@"
          '';
        };

        # The authoring skills, in ONE store path because they link to each
        # other. Its name is how `link-skills` knows a link of its own. The
        # folder's generated contract describes this working tree and links back
        # into docs/design, which a host does not receive.
        designSkills = pkgs.runCommand "design-layer-skills" { } ''
          cp -r ${./.agents/skills} "$out"
          chmod -R u+w "$out"
          rm -f "$out/AGENTS.md" "$out/CLAUDE.md"
        '';

        # ---------------------------------------------------------------------
        # The gate as a CALLABLE BUNDLE
        # ---------------------------------------------------------------------
        # The design-layer gate is three things that must travel together: the
        # scripts, the ONE declared schema they read their vocabulary from, and
        # the projected renderer library the compile imports. A host repo gets
        # all three by CALLING this flake — it copies nothing. The bundle is
        # one store path holding the scripts, the schema, and a FRESH
        # projection of that schema, so `nix run <this-flake>#check -- <dir>`
        # gates a directory that contains only design-layer files.
        #
        # The projection is built HERE, from the schema in this same source
        # tree. That makes the bundle self-consistent by construction: schema
        # and library can never disagree inside one store path.
        gateBundle =
          let
            source = fileset.toSource {
              root = ./.;
              fileset = fileset.unions (rendererSources ++ [ ./scripts ]);
            };
          in
          pkgs.runCommand "design-gate-bundle"
            {
              nativeBuildInputs = [
                pkgs.bash
                pkgs.python3
              ];
            }
            ''
              cp -r ${source} repo
              chmod -R u+w repo
              cd repo
              patchShebangs scripts

              mkdir -p "$out/scripts" "$out/schema" "$out/lib" "$out/skills"
              cp -r scripts/. "$out/scripts/"
              cp schema/design-schema.json "$out/schema/"
              # The skills that travel with the bundle. The format
              # specification is one of them: a consumer that pins the gate
              # gets the syntax its authors must write, from the same source
              # tree as the library that renders it. A bundle shipping the
              # renderer without the specification would gate a notation it
              # never taught.
              cp -r ${designSkills}/. "$out/skills/"
              # The HAND-WRITTEN library. render-project assembles a library
              # directory out of it, so the bundle has to carry it — a bundle
              # holding only the scripts would leave the assembler with nothing
              # to assemble, and it says so rather than emitting an empty one.
              cp lib/*.typ "$out/lib/"
              # This repository's own folder contracts describe its working
              # tree: each links back into docs/design, which the bundle does
              # not carry. They are generated here for this repo's agents and
              # are not part of what a host receives.
              find "$out/scripts" \( -name AGENTS.md -o -name CLAUDE.md \) -delete

              # The assembled library directory, made fresh from the bundled
              # schema. The library READS that schema at compile time, so the
              # assembly copies it in beside the .typ files.
              bash ./scripts/render-project schema/design-schema.json "$out/render"
            '';

        # The runtime PATH the gate scripts need: bash (render-project and the
        # shell gates), python3 (design-aggregate, token-coverage,
        # layer-integrity), git (layer-integrity's staleness advisory), and the
        # vendored renderer (the typst compile).
        # The design review composes a PDF from rendered pages, which the
        # standard library cannot do. Only that app carries the PDF library, so
        # a host that renders and checks pays nothing for it.
        reviewPython = pkgs.python3.withPackages (ps: [ ps.pymupdf ]);

        gateRuntime = [
          pkgs.bash
          pkgs.coreutils
          pkgs.python3
          pkgs.git
          typstRenderer
        ];

        # One app wrapper per entry point. Every app exports the two variables
        # that let a script find its half of the bundle:
        #
        #   $DESIGN_SCHEMA   the ONE declared schema (already honored by
        #                    design-aggregate and layer-integrity)
        #   $DESIGN_LIB_DIR  the directory holding designlib.typ, so the compile
        #                    imports the BUNDLED library instead of looking for
        #                    a `.render/` inside the target directory
        #
        # DESIGN_SCHEMA and DESIGN_LIB_DIR are not overwritten when the caller
        # already set one: a host pointing at its own schema or library keeps
        # that choice. The runtime PATH supplies the pinned policy wrapper, so
        # an ambient executable cannot replace the renderer.
        #
        # The store is read-only, so nothing is written into $out at run time —
        # the scripts write their scratch and their output under the TARGET
        # directory, which the caller owns.
        # Authored imports are layer-relative; render, check, context and units
        # use the same selected library for those imports and their own
        # compilation.
        prepareLayer = ''
          prepare_layer() {
            if [ -f "$1/design.typ" ]; then
              mkdir -p "$1/.render"
              if [ "$(realpath "$DESIGN_LIB_DIR")" != "$(realpath "$1/.render")" ]; then
                cp -RL --remove-destination --no-preserve=mode "$DESIGN_LIB_DIR/." "$1/.render/"
              fi
            fi
          }
        '';

        gateApp =
          name: script:
          let
            wrapper = pkgs.writeShellApplication {
              inherit name;
              runtimeInputs = gateRuntime;
              text = ''
                export DESIGN_SCHEMA="''${DESIGN_SCHEMA:-${gateBundle}/schema/design-schema.json}"
                export DESIGN_LIB_DIR="''${DESIGN_LIB_DIR:-${gateBundle}/render}"
                ${pkgs.lib.optionalString (script == "design-aggregate" || script == "design-context") ''
                  ${prepareLayer}
                  prepare_layer "''${1:-}"
                ''}
                ${pkgs.lib.optionalString (script == "design-units") ''
                  ${prepareLayer}
                  # design-units reads the outer layer and the layer of every
                  # --nested-project. It names them itself, so the argument
                  # rules live in one place; an invocation it refuses prints
                  # nothing here and reports its own error below.
                  if units_layers="$(${gateBundle}/scripts/${script} "$@" --layers 2>/dev/null)"; then
                    while IFS= read -r units_layer; do
                      if [ -n "$units_layer" ]; then
                        prepare_layer "$units_layer"
                      fi
                    done <<< "$units_layers"
                  fi
                ''}
                ${
                  if script == "design-review" then
                    ''
                      export DESIGN_REVIEW_FONT_DIR="''${DESIGN_REVIEW_FONT_DIR:-${pkgs.dejavu_fonts}/share/fonts}"
                      exec ${reviewPython}/bin/python3 ${gateBundle}/scripts/${script} "$@"
                    ''
                  else
                    ''
                      exec ${gateBundle}/scripts/${script} "$@"
                    ''
                }
              '';
            };
          in
          {
            type = "app";
            program = "${wrapper}/bin/${name}";
          };

        # Puts the skills above where a project's agents look.
        skillsApp = {
          type = "app";
          program = pkgs.lib.getExe (
            pkgs.writeShellApplication {
              name = "design-skills";
              runtimeInputs = gateRuntime;
              text = ''
                # Always the pinned skills: a link to another directory is not
                # one the script knows as its own, so it could not replace it.
                export DESIGN_SKILLS_DIR="${designSkills}"
                exec ${gateBundle}/scripts/link-skills "$@"
              '';
            }
          );
        };

        # The composite check app is also exposed to the self-test fixture so
        # the public render and freshness entry points remain covered.
        checkApp =
          let
            checkWrapper = pkgs.writeShellApplication {
              name = "design-check";
              runtimeInputs = gateRuntime;
              text = ''
                if [ "$#" -lt 1 ] || [ "$1" = "--help" ] || [ "$1" = "-h" ]; then
                  cat >&2 <<'USAGE'
                usage: design-check <layer-root> [repo-root] [--no-rendered-file] [--nested-project <repo-relative-project-root>]...

                  <layer-root>  the directory holding the root design.typ and the
                                per-context subdirectories (e.g. docs/design)
                  [repo-root]   the repo whose cross-links are checked; defaults
                                to the layer's enclosing git repo, else a fallback
                  --no-rendered-file
                                the layer keeps no committed PDF: it must still
                                compile, but a missing or stale design-layer.pdf
                                is not a violation. Explicit only; a missing
                                PDF never implies it.
                  --nested-project
                                repeatable exact repo-relative project root;
                                its layer is <project>/docs/design

                Runs aggregate freshness, token coverage, layer integrity,
                and the unit folder-contract checks for the outer layer and
                each declared nested project. Exit: 0 clean, 1 violation,
                2 error.
                USAGE
                  exit 2
                fi

                export DESIGN_SCHEMA="''${DESIGN_SCHEMA:-${gateBundle}/schema/design-schema.json}"
                export DESIGN_LIB_DIR="''${DESIGN_LIB_DIR:-${gateBundle}/render}"
                layer_arg="$1"
                if [ ! -d "$layer_arg" ]; then
                  echo "design-check: error: layer root not found: $layer_arg" >&2
                  exit 2
                fi
                layer_root="$(cd "$layer_arg" && pwd -P)"
                shift

                repo_arg=""
                repo_set=0
                nested_values=()
                aggregate_flags=()
                while [ "$#" -gt 0 ]; do
                  case "$1" in
                    --nested-project)
                      if [ "$#" -lt 2 ]; then
                        echo "design-check: error: --nested-project requires a value" >&2
                        exit 2
                      fi
                      nested_values+=("$2")
                      shift 2
                      ;;
                    --no-rendered-file)
                      aggregate_flags+=(--no-rendered-file)
                      shift
                      ;;
                    --help|-h)
                      echo "design-check: error: --help must be the first argument" >&2
                      exit 2
                      ;;
                    -* )
                      echo "design-check: error: unknown option: $1" >&2
                      exit 2
                      ;;
                    *)
                      if [ "$repo_set" -eq 1 ]; then
                        echo "design-check: error: too many positional arguments" >&2
                        exit 2
                      fi
                      repo_arg="$1"
                      repo_set=1
                      shift
                      ;;
                  esac
                done

                if [ "$repo_set" -eq 1 ]; then
                  if [ ! -d "$repo_arg" ]; then
                    echo "design-check: error: repo root not found: $repo_arg" >&2
                    exit 2
                  fi
                  repo_root="$(cd "$repo_arg" && pwd -P)"
                else
                  # DERIVE THE REPO FROM THE LAYER, never from the cwd.
                  #
                  # layer-integrity takes a REPO root — it walks a whole repo
                  # to find every layer artifact and ADR — so this wrapper has
                  # to name the repo the given layer belongs to. It used to
                  # guess by walking two levels up, on the convention that a
                  # layer sits at <repo>/docs/design. That guess is silent
                  # when it is wrong: `cd "$layer_root/../.."` succeeds for
                  # almost any path, so the $PWD branch below it was very
                  # nearly unreachable, and a layer that does NOT sit exactly
                  # two levels down resolved to whatever directory happened to
                  # be there — the repo's parent, a sibling checkout, or a
                  # tree with no layer in it at all. Checking an out-of-tree
                  # layer then reported on a repo the caller never named.
                  #
                  # The layer's own enclosing git repo is the answer that
                  # cannot drift, because it is a property of the layer rather
                  # than of the caller's shell. The two-levels-up convention
                  # stays only as the fallback for a layer outside any repo.
                  if repo_root="$(git -C "$layer_root" rev-parse --show-toplevel 2>/dev/null)"; then
                    :
                  elif repo_root="$(cd "$layer_root/../.." 2>/dev/null && pwd)"; then
                    :
                  else
                    repo_root="$PWD"
                  fi
                fi

                # document this exact repo-relative path and docs/design home
                # contract in the declared CLI schema.
                nested_projects=()
                nested_relpaths=()
                nested_seen=()
                for nested_value in "''${nested_values[@]}"; do
                  case "$nested_value" in
                    ""|/*|*\**|*\?*|*\[*|*\]*|*\{*|*\}*|*\\*)
                      echo "design-check: error: invalid nested project path: $nested_value" >&2
                      exit 2
                      ;;
                  esac
                  IFS='/' read -r -a nested_segments <<< "$nested_value"
                  for nested_segment in "''${nested_segments[@]}"; do
                    if [ -z "$nested_segment" ] ||
                      [ "$nested_segment" = "." ] ||
                      [ "$nested_segment" = ".." ]; then
                      echo "design-check: error: invalid nested project path: $nested_value" >&2
                      exit 2
                    fi
                  done

                  nested_lexical="$repo_root/$nested_value"
                  if [ ! -d "$nested_lexical" ]; then
                    echo "design-check: error: nested project not found or not a directory: $nested_value" >&2
                    exit 2
                  fi
                  nested_project="$(cd "$nested_lexical" && pwd -P)"
                  case "$nested_project/" in
                    "$repo_root/"*) ;;
                    *)
                      echo "design-check: error: nested project escapes repo root: $nested_value" >&2
                      exit 2
                      ;;
                  esac
                  if [ "$nested_project" = "$repo_root" ]; then
                    echo "design-check: error: nested project cannot be the repo root: $nested_value" >&2
                    exit 2
                  fi
                  nested_layer_lexical="$nested_project/docs/design"
                  if [ ! -d "$nested_layer_lexical" ]; then
                    echo "design-check: error: nested project has no layer root at <project>/docs/design: $nested_value" >&2
                    exit 2
                  fi
                  nested_layer="$(cd "$nested_layer_lexical" && pwd -P)"
                  case "$nested_layer/" in
                    "$nested_project/"*) ;;
                    *)
                      echo "design-check: error: nested layer escapes its project: $nested_value" >&2
                      exit 2
                      ;;
                  esac
                  for seen_project in "''${nested_seen[@]}"; do
                    if [ "$seen_project" = "$nested_project" ]; then
                      echo "design-check: error: duplicate nested project: $nested_value" >&2
                      exit 2
                    fi
                  done
                  nested_seen+=("$nested_project")
                  nested_projects+=("$nested_project")
                  nested_relpaths+=("$nested_value")
                done

                ${prepareLayer}
                prepare_layer "$layer_root"
                for nested_project in "''${nested_projects[@]}"; do
                  prepare_layer "$nested_project/docs/design"
                done

                ${gateBundle}/scripts/design-aggregate \
                  "$layer_root" "$layer_root/design-layer.pdf" --check \
                  "''${aggregate_flags[@]}"
                ${gateBundle}/scripts/token-coverage "$layer_root"
                integrity_args=("$repo_root")
                for nested_relpath in "''${nested_relpaths[@]}"; do
                  integrity_args+=(--exclude-project "$nested_relpath")
                done
                ${gateBundle}/scripts/layer-integrity "''${integrity_args[@]}"
                # THE UNIT CHECKS. Every path a unit lists exists, every
                # generated folder contract is fresh, and no folder carries a
                # contract no unit lists. A nested project's folders belong to
                # its own layer, so the outer run excludes exactly the
                # projects the integrity run excludes, and each nested project
                # is then checked against its own root.
                units_args=("$layer_root" "$repo_root" --check)
                for nested_relpath in "''${nested_relpaths[@]}"; do
                  units_args+=(--exclude-project "$nested_relpath")
                done
                ${gateBundle}/scripts/design-units "''${units_args[@]}"

                for nested_project in "''${nested_projects[@]}"; do
                  nested_layer="$nested_project/docs/design"
                  ${gateBundle}/scripts/design-aggregate \
                    "$nested_layer" "$nested_layer/design-layer.pdf" --check \
                    "''${aggregate_flags[@]}"
                  ${gateBundle}/scripts/token-coverage "$nested_layer"
                  ${gateBundle}/scripts/layer-integrity "$nested_project"
                  ${gateBundle}/scripts/design-units \
                    "$nested_layer" "$nested_project" --check
                done
              '';
            };
          in
          {
            type = "app";
            program = "${checkWrapper}/bin/design-check";
          };

        # treefmt config — one formatter per language present in this repo.
        treefmtEval = treefmt-nix.lib.evalModule pkgs {
          projectRootFile = "flake.nix";
          programs.nixfmt.enable = true; # Nix (RFC style)
          programs.prettier.enable = true; # Markdown / JSON / YAML
          programs.shfmt.enable = true; # Shell scripts
          programs.ruff-format.enable = true; # Python

          # The gate scripts carry no extension, so each formatter is told
          # which ones are its own. render-project is the only shell one.
          settings.formatter.shfmt.includes = [
            "scripts/render-project"
          ];
          # layer-integrity is a single extensionless python program — it reads
          # each layer file once into an index, which shell could not do without
          # spawning a process per match. Python, so ruff formats it, not shfmt.
          #
          # The other extensionless python programs (design-aggregate,
          # token-coverage) are deliberately NOT listed, so treefmt cannot see
          # their language and they go unformatted. Adding them here is a
          # one-line change that rewrites a few hundred lines across those
          # files; that reformat is a separate
          # decision from whatever else touches this config, and making it
          # here would bury it in an unrelated diff.
          # design-units was written after that decision and is listed from
          # its first commit, so it never carries an unformatted history.
          settings.formatter.ruff-format.includes = [
            "scripts/layer-integrity"
            "scripts/design-units"
            "scripts/design-review"
            "scripts/link-skills"
          ];
          settings.global.excludes = [
            # The widget gallery is the renderer-drift TEST FIXTURE, and a
            # figure block's body is VERBATIM Typst which prettier reads as
            # markdown. Measured directly: prettier rewrote
            # `import cetz.draw: *` to `import cetz.draw: \*`, which is invalid
            # Typst, so formatting the fixture broke the render.
            "fixtures/*"
            # A PDF is binary, and a text formatter handed one spends seconds
            # failing to parse it.
            "**/*.pdf"
          ];
        };
      in
      {
        devShells.default = pkgs.mkShell {
          packages = [
            pkgs.lefthook
            pkgs.poppler-utils # pdftotext, for the self-tests' outline check
            # The treefmt wrapper `nix fmt` resolves to. Putting it in the shell
            # is what makes formatting fast: without it every `nix fmt` call
            # re-evaluates the flake and realises each formatter from the store.
            treefmtEval.config.build.wrapper
            pkgs.shfmt
            reviewPython # python3, with the PDF library the design review uses
            pkgs.git
            pkgs.actionlint
            # the vendored renderer — the same binary CI and the gate run,
            # wrapped by the shared deterministic font policy
            typstRenderer
            pkgs.dejavu_fonts
          ];
          shellHook = ''
            export DESIGN_TEST_FONT_DIR=${pkgs.dejavu_fonts}/share/fonts
            export DESIGN_REVIEW_FONT_DIR=${pkgs.dejavu_fonts}/share/fonts
            export DESIGN_RAW_TYPST=${renderer}/bin/typst
            export DESIGN_RENDER_APP=${(gateApp "design-aggregate" "design-aggregate").program}
            export DESIGN_CHECK_APP=${checkApp.program}
            export DESIGN_CONTEXT_APP=${(gateApp "context" "design-context").program}
            export DESIGN_UNITS_APP=${(gateApp "units" "design-units").program}
            export DESIGN_SKILLS_APP=${skillsApp.program}
          '';
        };

        # A host's dev shell takes this one in, and each time it opens the
        # skills of the pinned version are linked:
        #
        #   pkgs.mkShell { inputsFrom = [ design-layer.devShells.${system}.skills ]; }
        #
        # A skill that cannot be linked is reported and never stops the shell.
        devShells.skills = pkgs.mkShellNoCC {
          shellHook = ''
            ${skillsApp.program} --if-ignored || true
          '';
        };

        # The bundle itself, buildable: `nix build .#gate-bundle` gives the
        # store path an installer or a CI job can reference directly.
        packages.snips = snips;
        apps.snips = {
          type = "app";
          program = pkgs.lib.getExe snips;
        };

        packages.skills = designSkills;
        apps.skills = skillsApp;

        packages.gate-bundle = gateBundle;
        packages.default = gateBundle;

        # The gate, callable against ANY directory from outside this repo, with
        # nothing copied into that directory.
        #
        #   nix run <flake>#project -- <schema.json> <out-dir>
        #   nix run <flake>#render  -- <layer-root> <out.pdf>
        #   nix run <flake>#units   -- <layer-root> [repo-root]
        #   nix run <flake>#check   -- <layer-root> [repo-root]
        #
        # project, render and units are thin pass-throughs to one script each;
        # units also places the library beside each --nested-project layer.
        # check is the COMPOSITE: the freshness check, token coverage, layer
        # integrity, and the unit folder-contract checks in sequence.
        apps.project = gateApp "render-project" "render-project";

        # The renderer, callable on its own. `check` VERIFIES the rendered
        # document (regenerate-and-compare), which presupposes one exists — so a
        # host needs a way to BUILD it the first time, and after every authoring
        # change. That is this app.
        #
        # IT IS NAMED FOR WHAT IT DOES, not for how it does it. The old name,
        # `aggregate`, described the mechanism — the script concatenates the
        # contexts — and a caller reaching for the thing that produces the
        # document does not think "aggregate", they think "render". Measured
        # cost of the wrong name: the framework's own install skill documented a
        # `render` app that did not exist, because whoever wrote it reached for
        # the obvious word.
        apps.render = gateApp "design-aggregate" "design-aggregate";

        # The old name, kept working. A host pins this flake by revision and
        # calls `#aggregate` from its commit hook and its CI; renaming without
        # an alias would break every one of them at the next bump, which is a
        # cost the rename does not justify. The alias is the whole deprecation
        # path: both names run the same program, and the old one retires only
        # once the hosts have moved.
        apps.aggregate = gateApp "design-aggregate" "design-aggregate";

        # The folder-contract generator. `check` VERIFIES every generated
        # AGENTS.md region the way it verifies the PDF — regenerate and
        # compare — so a host needs the app that WRITES them, after every
        # change to a unit. It sits beside `render` for the same reason
        # `render` exists.
        apps.units = gateApp "units" "design-units";
        apps.check = checkApp;

        # The ephemeral agent-context projection. It uses the same pinned
        # Typst, schema, and projected library as the renderer and gate.
        apps.context = gateApp "context" "design-context";
        apps.review = gateApp "design-review" "design-review";

        # THE GUIDELINE PASS — reference, deliberately NOT a gate.
        #
        # The library holds two classes of rule. An INVARIANT is a hard error
        # in every render: a statement block with no title is a claim nobody
        # can cite. A GUIDELINE is advice about the document a reader will
        # get — a title running long, a bullet running to five sentences, an
        # empty grid — and it is silent by default, because a design document
        # is read by someone who did not write it and cannot act on a lint
        # note.
        #
        # Guidelines therefore render nothing and, until this app existed,
        # could be reached by NOTHING: `strict` appeared in no app, no check,
        # and no hook, so all twelve were unreachable code that read as
        # enforcement to anyone who grepped for them.
        #
        # This app is the reachable door, and it stays OUT of `check` and out
        # of the commit hook on purpose. A guideline names a document that
        # could read better, never one that is wrong, so blocking a commit on
        # one would impose a house style through a mechanism meant for
        # correctness. An author runs it when they want the sweep:
        #
        #   nix run <flake>#lint -- <layer-root>
        #
        # Exit: 0 no guideline fires, 1 at least one does (named, with its
        # source line), 2 usage error.
        apps.lint =
          let
            lintWrapper = pkgs.writeShellApplication {
              name = "design-lint";
              runtimeInputs = gateRuntime;
              text = ''
                if [ "$#" -lt 1 ] || [ "$1" = "--help" ] || [ "$1" = "-h" ]; then
                  cat >&2 <<'USAGE'
                usage: design-lint <layer-root>

                  <layer-root>  the directory holding the root design document
                                and the per-context subdirectories

                Renders the layer with every GUIDELINE promoted to an error and
                reports the first one that fires. Guidelines are advisory: this
                is a pass an author asks for, never part of the gate.

                Exit: 0 clean, 1 a guideline fired, 2 usage error.
                USAGE
                  exit 2
                fi

                export DESIGN_SCHEMA="''${DESIGN_SCHEMA:-${gateBundle}/schema/design-schema.json}"
                export DESIGN_LIB_DIR="''${DESIGN_LIB_DIR:-${gateBundle}/render}"
                export DESIGN_STRICT=1

                out="$(mktemp -d)"
                trap 'rm -rf "$out"' EXIT
                if ${gateBundle}/scripts/design-aggregate \
                  "$1" "$out/lint.pdf"; then
                  echo "design-lint: no guideline fired in $1"
                else
                  exit 1
                fi
              '';
            };
          in
          {
            type = "app";
            program = "${lintWrapper}/bin/design-lint";
          };

        # `nix fmt` runs treefmt across the repo.
        formatter = treefmtEval.config.build.wrapper;

        # `nix flake check` verifies everything is formatted.
        checks.formatting = treefmtEval.config.build.check ./.;
        checks.design-review =
          pkgs.runCommand "design-review-self-test"
            {
              nativeBuildInputs = [
                pkgs.bash
                reviewPython
                pkgs.git
                pkgs.ripgrep
                pkgs.poppler-utils
                typstRenderer
              ];
              DESIGN_REVIEW_APP = (gateApp "design-review" "design-review").program;
              DESIGN_REVIEW_FONT_DIR = "${pkgs.dejavu_fonts}/share/fonts";
            }
            ''
              export HOME="$TMPDIR"
              export GIT_CONFIG_NOSYSTEM=1
              bash ${./scripts/design-review.test.sh} ${./.}
              touch "$out"
            '';

        checks.snips = snips;

        checks.workflow-lint =
          let
            source = fileset.toSource {
              root = ./.;
              fileset = ./.github;
            };
          in
          pkgs.runCommand "workflow-lint"
            {
              nativeBuildInputs = [ pkgs.actionlint ];
            }
            ''
              cd ${source}
              actionlint .github/workflows/*.yml
              touch $out
            '';

        # THIS REPOSITORY'S OWN LAYER, gated the way a host gates its own.
        # docs/design describes this repo's parts as units, the PDF beside it
        # is rendered from them, and lib/, schema/, fixtures/, scripts/ and
        # .agents/skills/ each carry a folder contract generated from them. Nothing
        # held those artifacts to their source: a unit could change, or a
        # generated region be edited by hand, and `nix flake check` and CI
        # stayed green. This runs the public check app over the checkout — the
        # PDF fresh, every link resolving, every folder contract fresh — so a
        # change to a unit that was not regenerated fails here.
        #
        # The sandbox copy is made a git work tree, because outside one the scan
        # of instruction files passes over hidden folders, and .agents/skills
        # is one. The copy holds exactly the tracked files.
        checks.own-layer = pkgs.runCommand "own-layer" { nativeBuildInputs = [ pkgs.git ]; } ''
          cp -r ${./.} repo
          chmod -R u+w repo
          cd repo
          export HOME="$TMPDIR"
          git init -q .
          git add -A
          ${checkApp.program} docs/design .
          touch $out
        '';

        # Every gate script's fixture-based self-test. This is what establishes
        # the correctness of this repo: its own layer above exercises
        # integration, and tests — not dogfooding — are the proof.
        checks.gate-self-tests =
          pkgs.runCommand "gate-self-tests"
            {
              nativeBuildInputs = [
                pkgs.bash
                pkgs.python3
                pkgs.git # layer-integrity's gitignore-prune fixture
                pkgs.ripgrep # rendered SVG/PDF assertions in native tests
                pkgs.poppler-utils # pdftotext — the chapter assertion reads the PDF
                typstRenderer # the render seam with the deterministic font policy
                pkgs.dejavu_fonts # real host-font conflict in the font regression
              ];
            }
            ''
              cp -r ${./.} repo
              chmod -R u+w repo
              cd repo
              # The fixtures `git init` throwaway repos; give git a writable
              # HOME and an identity inside the sandbox.
              export HOME="$TMPDIR"
              export GIT_CONFIG_NOSYSTEM=1
              export GIT_AUTHOR_NAME=check GIT_AUTHOR_EMAIL=check@localhost
              export GIT_COMMITTER_NAME=check GIT_COMMITTER_EMAIL=check@localhost
              export DESIGN_TEST_FONT_DIR=${pkgs.dejavu_fonts}/share/fonts
              # Keep the raw packaged binary available to the regression. The
              # PATH command is policy-wrapped, so the test must bypass that
              # outer shell to prove the Python subprocess policy itself.
              export DESIGN_RAW_TYPST=${renderer}/bin/typst
              export DESIGN_RENDER_APP=${(gateApp "design-aggregate" "design-aggregate").program}
              export DESIGN_CHECK_APP=${checkApp.program}
              export DESIGN_CONTEXT_APP=${(gateApp "context" "design-context").program}
              export DESIGN_UNITS_APP=${(gateApp "units" "design-units").program}
              export DESIGN_SKILLS_APP=${skillsApp.program}
              # The tests exec the gate scripts directly; /usr/bin/env does
              # not exist in the sandbox.
              patchShebangs scripts
              bash ./scripts/layer-integrity.test.sh
              bash ./scripts/widget-coverage.test.sh
              # The offline guarantee, asserted where it is REAL: the build
              # sandbox has no network, so a package the vendored set failed to
              # carry cannot be silently fetched the way it can on a laptop
              # with a warm cache.
              bash ./scripts/vendored-offline.test.sh
              bash ./scripts/designlib-native.test.sh
              bash ./scripts/design-context.test.sh
              bash ./scripts/design-context-app.test.sh
              bash ./scripts/design-units.test.sh
              bash ./scripts/diagram-viewpoints.test.sh
              bash ./scripts/typst-layer.test.sh
              bash ./scripts/token-coverage.test.sh
              bash ./scripts/link-skills.test.sh
              touch $out
            '';

        # The projector is the seam between the ONE declared schema and the
        # renderer library every compile imports. This repo commits no
        # projection — the bundle builds one fresh — so freshness here means
        # something stricter and simpler: the projector RUNS against the
        # committed schema and produces the library the renderer needs. A
        # schema edit that breaks projection fails the flake.
        checks.projection-freshness =
          let
            source = fileset.toSource {
              root = ./.;
              fileset = fileset.unions (rendererSources ++ [ ./scripts/render-project ]);
            };
          in
          pkgs.runCommand "projection-freshness"
            {
              nativeBuildInputs = [
                pkgs.bash
                pkgs.python3
              ];
            }
            ''
              cp -r ${source} repo
              chmod -R u+w repo
              cd repo
              patchShebangs scripts
              fresh="$TMPDIR/projection"
              bash ./scripts/render-project schema/design-schema.json "$fresh"
              if [ ! -f "$fresh/designlib.typ" ]; then
                echo "projection failed: no designlib.typ produced from the schema" >&2
                exit 1
              fi
              # Projecting twice must give the same bytes: the bundle is built
              # by projecting on demand, so a nondeterministic projector would
              # make two bundles of one schema disagree.
              again="$TMPDIR/projection-again"
              bash ./scripts/render-project schema/design-schema.json "$again"
              if ! diff -r "$fresh" "$again" >/dev/null 2>&1; then
                echo "projection is not deterministic: two runs of one schema differ" >&2
                diff -r "$fresh" "$again" >&2 || true
                exit 1
              fi
              echo "projection clean: the schema projects, deterministically"
              touch $out
            '';
      }
    );
}
