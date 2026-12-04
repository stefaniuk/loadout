# Documentation

This page is the entrypoint for the repository's supporting documentation. Start
here when the root [README](../README.md) is no longer detailed enough for the
task in front of you.

## How to use this documentation set

The root [README](../README.md) explains what the repository is, why it exists,
and how to get to a first successful run. The documents under `docs/` carry the
current-state detail behind that landing page.

Use the links below to pick the right level of detail. Generated files stay
generated, and evidence-only reports stay out of the canonical guidance path.
Feature-scoped spec history lives under `specs/` only when a repository is using
the spec-kit workflow. This repository does not currently ship a `specs/` tree.

## Documentation index

- [onboarding.md](onboarding.md) explains setup, validation, selective installs
  and contributor flow.
- [Contributing](../.github/CONTRIBUTING.md) explains how to contribute.
- [architecture.md](architecture.md) explains the customisation model,
  lifecycle, governance gates and hook boundaries.
- [conventions.md](conventions.md) defines naming, placement, frontmatter and
  ADR rules.
- [workflow-modes.md](workflow-modes.md) explains how the workflow mode keeps
  the agent to Spec Kit or Superpowers, and how to change the modes.
- [guides/README.md](guides/README.md) indexes the shared setup and tooling
  guides under `guides/template/`.
- `docs/adr/` stores long-lived architecture and tooling decisions, including
  the template's [Technology Recommendations](adr/Technology_Recommendations.md).

The wider documentation system also reserves canonical homes for
`docs/reference/`, `docs/how-to/`, `docs/tutorials/`, `docs/explanation/`,
`docs/operations/`, `docs/developers/`, and `docs/users/`. Create those areas
only when the repository ships matching surfaces or evidence-backed content.

## Generated inventories and reports

- `.copilot/analysis/` holds local ephemeral analysis artefacts for
  Copilot-assisted work. Keep normative guidance in canonical docs instead.
- Update this page when the documentation set gains a new canonical area.
