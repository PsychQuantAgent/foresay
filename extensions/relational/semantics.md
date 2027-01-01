# Foresay Relational Extension — Semantics

> Version: see `../../VERSION`. The relational instance of `../../core/semantics.md`
> (formal semantics by citation).

## Host

The host is a **relational data store**. Its formal semantics is **relational
algebra** (Codd) — operations over sets of tuples. Foresay does not redefine it;
the tables below *cite* it.

## Read constructs — pipeline ⟼ relational algebra

| Foresay construct (pipeline)  | Relational-algebra denotation |
|----------------------------|-------------------------------|
| `{source}`                 | a relation R (a set of tuples) |
| `filter(C)`                | selection — σ(R) with condition C |
| `select(cols)`             | projection — π(R) onto `cols` |
| `join(S, on: k)`           | join — R ⋈ S on key `k` |
| `group(D) -> aggregate(A)` | grouping with aggregation — the extended-algebra γ operator: group by `D`, aggregate `A` |
| `sort(spec)`               | output **ordering** — not a relational operator; acts on the rendered result |
| `limit(n)`                 | output **truncation** — not a relational operator; acts on the rendered result |

`sort` and `limit` are *presentation* operations. They are kept in the
grammar because the confirmation must show them, but they have no
relational-algebra denotation — a relation is a set, and a set is unordered.

## sql_like ⟼ pipeline

The `sql_like` format is sugar. `transform S to T as O grouped by D where C`
denotes the same algebra as the pipeline `S -> filter(C) -> group(D) ->
aggregate(O)`. Operation order in `sql_like` is *implicit* (WHERE before
GROUP BY); the pipeline makes it explicit. Where order is ambiguous, prefer
the pipeline — see trigger D5.

## Operation constructs ⟼ relational data-modification

| Foresay `operation` construct          | Denotation |
|-------------------------------------|------------|
| `UPDATE on T with A affecting C`     | `UPDATE T SET A WHERE C` |
| `DELETE on T affecting C`            | `DELETE FROM T WHERE C` |
| `INSERT on T with V`                 | `INSERT INTO T VALUES V` |

These mutate the store.

## When a write is reversible

Core's RV1–RV3 (`../../core/protocol.yaml` `workflow.reversible`), applied to each
write. RV1 fails for any of them when a trigger or a downstream job sends
something to another person, or acts on the change in a way the undo does not
reverse. RV2 is the cost of the statement, as the host declared it.

| Write | What RV3 needs before the run |
|-------|-------------------------------|
| `UPDATE` | the keys and old values of every affected row, saved where the host can read them back; where a key changes, the old and the new key, and the rows a cascade changes |
| `DELETE` | a full copy of every affected row, and of every row a cascade removes or changes |
| `INSERT` | a way to identify the new rows: known keys, or a statement that returns them; fails where the insert replaces or merges existing rows whose old values were not saved |
| `CREATE` | nothing of that name existed; the undo is to drop it |

Inside an open transaction a statement that the store can roll back, and that sets
off nothing outside the store, may run first, for example to count the rows: until the `COMMIT` it takes effect for nobody, so it
belongs to the dryrun. The act is the `COMMIT`, rendered as the change it makes
permanent. Before it, either RV1–RV3 all pass or there is evidence EN1, EN2, or EN3
(core `enforcement`).
Many stores commit `DROP`, `TRUNCATE`, and other schema statements by themselves;
`ROLLBACK` is no undo there. A backup counts only if the host has checked that it
exists and contains the affected rows. Any other write statement (`DROP`,
`TRUNCATE`, `ALTER`) has no row here and is tested each time.

## Pre/post-conditions the confirmation MUST surface

Per `../../core/semantics.md`, each operation names the conditions a
confirmation must make visible:

- **`operation` (any write)** — the estimated **affected-row count** and
  whether the change is **reversible**. Rendered by the `operation` shape.
- **`join`** — the **join key**. A wrong key silently changes the result set;
  the confirmation must show it.
- **`group` / `aggregate`** — the **aggregate function** (sum vs count vs avg).
  Left implicit, it is a frequent misread — trigger D4.

## Versioned extension

A new relational construct is added by a new `grammar.ebnf` production *plus*
a new row in the tables above, in a new version (`concept.md` §4.5). The
citation tables above are the normative semantics of this extension.
