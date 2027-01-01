# Foresay Extensions

An **extension** specializes the host-agnostic Foresay core (`../core/`) for
one host system. `relational/` — SQL-style data queries — is the canonical
extension and the protocol's original special case: it is *how* Foresay
reaches what SQL reaches, by rendering the query as an explicit pipeline and
citing relational algebra for its meaning (`relational/semantics.md`). Every
other extension performs the same move against its own host's semantics.

## What an extension is

An extension is a directory under `extensions/`, named for its host. It
supplies, for that host:

| Artifact | Purpose | Required |
|----------|---------|----------|
| `protocol.yaml` | concrete confirmation formats (rendering the core `read` / `operation` / `disambiguation` shapes), concrete report formats (rendering the core `report_format_shapes.operation` and `read_with_notes`), concrete records (`record_format_shapes`), and concrete disambiguation triggers | yes |
| `grammar.ebnf` | the host's operation grammar — the closed operation set and its syntax | yes |
| `semantics.md` | formal semantics by citation — each operation mapped to a host operation that already has a specification, and how each is tested for reversibility (see `../core/semantics.md`) | yes |
| `dictionary.yaml` | host / domain vocabulary — terms, aliases, definitions. When present it is the **centralized reference** for the host's term→operation mappings: rendering and disambiguation consult it rather than each inventing vocabulary (the surviving discipline of legacy rule `NSQL_R01`, per #16) | optional |

An extension's `protocol.yaml` `meta.extends` MUST point at
`../../core/protocol.yaml`.

## What an extension supplies, in §4 terms

(`§` references are to `../docs/concept.md`.)

- **A closed operation set** — the `function` core (§4.2). The host's verbs;
  finite; enumerated in the extension's `grammar.ebnf`. A host that can run any
  command has no finite set. Its extension enumerates the acts that may run without
  a new confirmation, and leaves every other act to core's tests and the confirm
  branch, as [`claude-code/`](claude-code/) does.
- **Concrete disambiguation triggers** under the core taxonomy
  (`function_ambiguity` / `argument_vagueness` / `argument_ambiguity`).
- **A host-semantics citation** — `semantics.md` maps each operation to the
  host's own, pre-existing formal operation. Foresay invents no semantics (§4.4).
- **A report format** — how this host states what a directly-run operation
  actually did, and how to undo it. The traceable branch skips the confirmation gate, so the report
  is what it owes instead; an extension that renders confirmations but no report
  leaves that branch undefined. There is deliberately **no report
  for a read with nothing to add**: its result *is* its report, so there is nothing
  to render. A read has one only when there is something its result does not show:
  a value the host chose, an assumption, or residue. That absence is
  stated rather than left silent — an unstated absence is invisible, which is
  how the core carried a report obligation with no report shape until v4.2.0.

- **Which acts a standing grant may cover** — optional. `protocol.yaml`
  `grantable_acts` is a closed list; for each act it says whether it always reaches
  others and whether a grant may accept that unreviewed (core
  `workflow.standing_grant`). An extension without the list offers no standing
  grants.
- **How each operation is tested for reversibility** — `semantics.md` says, per
  operation, what RV1–RV3 need (core `workflow.reversible`).

## Versioned extension

Adding a host operation is a deliberate, spec-bearing act: a new
`grammar.ebnf` production *plus* a new row in the extension's `semantics.md`
citation table, in a new version. This is *versioned formal extension*
(§4.5) — not the organic drift of natural language.

## Worked example — a non-relational extension

`../examples/email_archive_case_study.md` documents Foresay adopted for Apple
Mail archive operations (the `che-apple-mail-mcp` plugin). It is the
reference example of building an extension for a non-relational host:

- the operation set is mail operations (`archive`, `move`, `delete`, search),
  not relational algebra;
- the pipeline format ports directly: `Mail -> filter(...) -> sort(...)`;
- the disambiguation taxonomy ports — concrete triggers are re-derived for
  the mail domain (relational D1–D5 became mail E1–E5);
- it surfaces the **enforcement** gap — see below.

## Enforcement is the host's job

Foresay is a *protocol*, not a *runtime*. A perfectly-written confirmation
protocol can still be skipped by a host LLM under conversational load — Foresay
has no recourse of its own. What it asks of the host depends on what a skipped
phase costs:

- **Before an irreversible operation runs**, the host MUST have evidence on
  record: the confirmation and the answer to it, a tool-level approval for this
  execution, or the record of a pre-confirming request or a standing grant
  (`core/protocol.yaml` `enforcement`).
  A task-tracker entry does not count.
- **For every other phase**, an adopting host SHOULD bind the phase to a
  commitment device that makes skipping it observable; the email case study uses
  a task-tracker entry per phase.

Foresay's responsibility ends at specifying the protocol — enforcing it is the
host's.
