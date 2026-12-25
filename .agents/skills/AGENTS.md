<!-- design-units:begin -->
<!-- Generated from the design layer by design-units. Do not edit between these markers: change the unit in its Typst source and regenerate. -->
<!-- prettier-ignore-start -->

## Design unit: Documentation guidance

Overview: Two skills travel with the gate. `document-design` selects what a newcomer needs and where explanation stops. `design-document-syntax` owns exact notation and mechanical contracts.

Interface:

- `.agents/skills/document-design/SKILL.md` states the baseline unit contract and when each optional block applies.
- `.agents/skills/design-document-syntax/SKILL.md` states file homes, calls, vocabularies, and commands.
- The `skills` app links both into a host project, and a dev shell that includes the `skills` shell does so each time it opens.

Invariants:

- The syntax skill describes only what the library, the schema, or a gate script decides.
- Neither skill names a sibling framework or a host workflow.
- A host links the skills of the version it pins and keeps no copy.

Side effects: None

Verification: `scripts/link-skills.test.sh` holds the linking. Nothing mechanical holds the text: the gallery and the self-tests hold the contracts it describes.

Source: [docs/design/design.typ#unit-documentation-guidance](../../docs/design/design.typ#unit-documentation-guidance)

Full unit: `nix run .#context -- docs/design --unit documentation-guidance`

<!-- prettier-ignore-end -->
<!-- design-units:end -->
