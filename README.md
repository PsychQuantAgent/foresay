# Foresay: Human-AI Confirmation Protocol

A structured format an AI uses to confirm its understanding of a request
before acting — eliminating ambiguity through a short dialogue.

> **Key insight**: Foresay is not a language humans need to learn. It is a
> format the AI uses to show what it understood, so humans can confirm or
> correct before anything that cannot be undone runs, unless they already said yes
> to exactly that.

> **The name.** *foresay* (v.) — "to say beforehand; predict, foretell"; also
> "to decree, ordain, appoint" (Wiktionary). It names the protocol's atomic
> move: the AI **says beforehand** what it would do, so a human can confirm,
> correct, or refuse before anything runs.
>
> **Where SQL went.** The old name asserted `NSQL ⊃ SQL`. Dropping `SQL` from
> the name does not drop the claim — it only means the claim has to be
> *stated* rather than spelled: **Foresay reaches what SQL reaches, without
> the human writing SQL.** A data query goes through `extensions/relational/`,
> whose grammar renders the request as an explicit pipeline and whose
> `semantics.md` **cites relational algebra** for what that pipeline means
> (`core/semantics.md` — Foresay never invents a semantics, it cites the
> host's). So the precision is SQL's, the writing is the AI's, the assent is
> the human's. Relational is the *canonical* host — the protocol's original
> special case — not the limit of what a host can be.
>
> **Not** [NumbersStation's NSQL](https://github.com/NumbersStationAI/NSQL)
> (a text-to-SQL model family) and **not** NoSQL. This project was named
> `NSQL` until 2026-07 and renamed for exactly that collision — plus the old
> name mis-stated the protocol's category.

## How It Works

```
┌─────────────────────────────────────────────────────────────────┐
│                       Confirmation Loop                          │
│   Human                          AI                              │
│     │   natural-language request  │                              │
│     │ ───────────────────────────>│  parse → function + arguments │
│     │                             │  identify ambiguity           │
│     │     structured confirmation │                              │
│     │ <───────────────────────────│                              │
│     │   "對" / "不對，改成..."      │                              │
│     │ ───────────────────────────>│  execute or iterate           │
└─────────────────────────────────────────────────────────────────┘
```

A request decomposes into a **function** (the operation) and its
**arguments** (what it acts on). The AI first works out what it would do,
without doing it, and then takes one of these branches:

- **Not clear**: it asks which interpretation is meant. If the human's own words
  already favor one of them and the act can be undone, it runs that one and states the
  assumption.
- **Clear but not reversible**: it renders a confirmation, and nothing runs until
  the human confirms, unless the request itself already confirmed the act or the
  human gave a standing grant for it.
- **Clear and reversible**: it runs directly and reports what it did and how to
  undo it.

The diagram shows the exchange when the AI asks or confirms. The whole branch in one block is in the guide,
[Compact Rendering](docs/guide.md#compact-rendering).

## Example (relational host)

**User**: 找出高價值客戶

**AI**: 「高價值客戶」有幾種定義：

1. RFM 分數 ≥ 4（推薦）
2. 年消費 > $10,000
3. Top 10% 消費者

您想用哪一個？

**User**: 1

**AI**: [執行查詢]

```
Customers
  -> filter(rfm_r >= 4 AND rfm_f >= 4 AND rfm_m >= 4)
```

[結果表格]

The answer makes the request clear, and a query changes nothing, so it runs
without a second question.

## Architecture

Foresay is a **host-agnostic core** plus per-host **extensions**.

```
foresay/
├── core/                   # the host-agnostic protocol
│   ├── protocol.yaml        #   confirmation loop, confirmation + report
│   │                        #   shapes, disambiguation taxonomy, workflow
│   ├── grammar.ebnf         #   the rendering envelope (function/argument)
│   └── host-profile.md      #   format of a host's declarations and standing grants
│
├── extensions/             # per-host specializations
│   ├── relational/          # SQL-style data queries — the canonical case
│   │   ├── protocol.yaml    #   pipeline / sql_like / operation formats
│   │   │                    #   + the operation report format
│   │   ├── grammar.ebnf     #   relational grammar
│   │   └── dictionary.yaml  #   relational + business vocabulary
│   └── claude-code/         # acts of a coding agent: what a standing grant may cover
│
├── 00_principles/          # the citable principle catalog
│   ├── INDEX.md             #   flat list of every catalog entry
│   ├── meta/                #   MP-tier foundational axioms
│   └── pragmatics/          #   P-tier language-usage principles
│
├── loader/, bin/, hooks/, .claude-plugin/   # the Claude Code plugin
│
├── scripts/                # the checks, a Swift package (run in CI)
│   ├── Sources/ForesayChecks/   # core self-consistency; catalog INDEX ↔ files ↔ frontmatter
│   └── Tests/
│
├── docs/
│   ├── concept.md           # whitepaper — §4 is the function/argument model
│   └── guide.md             # implementation guide
│
├── examples/                # dialogue examples
│   └── email_archive_case_study.md   # a non-relational adoption (Apple Mail)
│
└── VERSION                  # protocol version — single source of truth
```

## Documentation

| Document | Description |
|----------|-------------|
| [Concept Paper](docs/concept.md) | Theory — incl. §4, the function/argument model |
| [Ambiguity](docs/ambiguity.md) | What a grammar can and cannot eliminate — the three layers, the inherent-ambiguity theorem, the localize-don't-eliminate principle |
| [Implementation Guide](docs/guide.md) | How to adopt Foresay in an AI system |
| [`core/protocol.yaml`](core/protocol.yaml) | The host-agnostic protocol |
| [`core/host-profile.md`](core/host-profile.md) | What a host declares in advance, and how to check it |
| [`loader/`](loader/) | The Claude Code plugin: how to install it and what it does |
| [`extensions/claude-code/`](extensions/claude-code/) | Acts of a coding agent, with an example profile |
| [`extensions/relational/`](extensions/relational/) | The canonical SQL-query extension |

## Principle Catalog

`00_principles/` is the **citable** layer of Foresay — every principle has a stable ID,
lifecycle metadata, and a fixed filepath, so downstream code can cite `Foresay MP01` and
trust the anchor. It complements (does not replace) `docs/` (the readable whitepaper) and
`core/` (the formal grammar).

Start at [`00_principles/INDEX.md`](00_principles/INDEX.md) for the full catalog;
[`00_principles/README.md`](00_principles/README.md) documents the tier taxonomy and
contributor conventions.

## Key Principles

1. **Read-Only for Humans** — users confirm/correct, they don't write Foresay.
2. **Explicit over Implicit** — every operation and assumption is visible.
3. **Dynamic Confirmation Loop** — consensus is reached through dialogue.
4. **Clarify before what cannot be undone** — never act on a guess. What can be
   undone may run on a stated assumption, and only when the user's own words or an
   earlier choice support it.

## When to Use Foresay

The shape Foresay fits: a **vague natural-language request that triggers an
operation with real consequences** — data queries, bulk updates, file or
email operations, anything irreversible at scale. Skip it for precise,
single-resource, read-only actions.

## Using It in Claude Code

```
/plugin install foresay --marketplace PsychQuantAgent/foresay
```

Then write a host profile and add one line to your `CLAUDE.md`, as described in
[`loader/README.md`](loader/README.md).

## Checking a Change

Needs Swift 6 (on macOS it comes with Xcode; for Linux and Windows see
[swift.org/install](https://www.swift.org/install/)). From the repository root:

```bash
swift run --package-path scripts foresay-check conformance
swift run --package-path scripts foresay-check index
swift run --package-path scripts foresay-check profile extensions/claude-code/example-profile.yaml
swift test --package-path scripts
```

## Issue Numbers in These Files

The protocol was developed in a private repository. References such as `#10` or
`issue #16` in the documents, the specification comments, and the scripts point to
that repository's tracker, not to issues of this one. The surrounding text states
what each of them was about.

## License

[MIT](LICENSE)

---

*Foresay — host-agnostic confirmation protocol. Version: see [`VERSION`](VERSION).*
