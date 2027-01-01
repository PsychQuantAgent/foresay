# Host Profile — Format

A host profile is where a host keeps what `protocol.yaml` `host_declaration` asks it
to state in advance. It is data, so that it can be checked, and so that a case that
merely resembles an entry is not read into it.

The profile holds personal permissions. It stays on the host's machine and is not
part of this repository. An example is
[`../extensions/claude-code/example-profile.yaml`](../extensions/claude-code/example-profile.yaml).

```bash
swift run --package-path scripts foresay-check profile <file> --root .
```

| Exit code | Meaning | Standard output |
|---|---|---|
| 0 | The profile is valid. | The profile as JSON, with `acts`: what the extension says about each act it names, including its limits. |
| 1 | It is not. Standard error lists why. | Empty. |
| 2 | The check could not run: the file cannot be read as UTF-8 text, or the arguments are wrong. | Empty. |

Anything but 0 grants nothing. Anything that loads a profile reads this JSON and
does not parse the YAML itself, so that there is one reading of the format. `render`
in place of `profile` does the same check and prints instructions for a session; the
Claude Code plugin in [`../loader/`](../loader/) uses it.

## Top level

| Field | Required | Meaning |
|-------|----------|---------|
| `foresay` | yes | The protocol version it was written for. Its major version must be this repository's, and it must not be newer. |
| `host` | yes | A directory under `extensions/`. A profile that names acts needs an extension with `grantable_acts`. |
| `prevails_over` | no | Other rules in the host's context that this profile prevails over, each named so that a reader can find it. |
| `undo_window_hours` | no | How long an undo must last. 24 when absent. |
| `ordinary_cost` | no | What a request may spend without asking. |
| `incidental_text` | no | Kinds of text that PC3 does not count as excess. |
| `pre_confirmable_acts` | no | Acts that a request may pre-confirm. |
| `reversible_operations` | no | Operation types with a known undo. |
| `standing_grants` | no | Permissions given in advance. |

A field that is not in these tables is an error, so that a misspelled condition does
not pass unnoticed. So is a field that appears twice, and a YAML tag (`!!null`, `!x`) that
changes what a value or a field is. `true` and `false` are written out, and numbers
are plain digits.

## `reversible_operations`

| Field | Required | Meaning |
|-------|----------|---------|
| `operation` | yes | The operation type. |
| `undo` | yes | The step that undoes it. |
| `compensation` | no | `true` when the undo is a compensating step that leaves the original in place. |
| `conditions` | no | When the listing holds, as below. |

## `standing_grants`

| Field | Required | Meaning |
|-------|----------|---------|
| `id` | yes | Unique in the profile; lower-case letters, digits, and hyphens. The record and the report name it. |
| `act` | yes | One act from the extension's `grantable_acts`. |
| `conditions` | yes | At least one. |
| `delivers` | yes | `true` when the act fails RV1 under these conditions. |
| `independent_check` | see below | Who checks the content before it is delivered. |
| `unreviewed` | see below | Why the requester accepts delivery without that check. |
| `reason` | yes | Why the grant exists. |
| `date` | yes | When the requester approved it, as `YYYY-MM-DD`. |

When `delivers` is `true`, exactly one of `independent_check` and `unreviewed` is
present, and `unreviewed` only for an act the extension allows it for. When `delivers`
is `false`, neither is present.

## `conditions`

| Field | Required | Meaning |
|-------|----------|---------|
| `text` | yes | What must hold. |
| `checked_by` | yes | `program` or `judgment`. |
| `check` | with `program` | The command, or the gate of another tool, that decides it. A gate is referred to, not copied. |

## `independent_check`

| Field | Required | Meaning |
|-------|----------|---------|
| `reviewers` | yes | Who reviews. None of them wrote the content. |
| `other_family` | yes | Which of them is a human or a model of another family than the author. |
| `verdict_read_by` | yes | The program that reads the verdict. |
| `tests` | yes | The tests or CI that must also pass, or `none` where the content has none. The other three cannot be `none`. |

## What validation does not show

It shows that the profile is complete and uses acts the extension allows. It does not
show that a condition is strict enough, that a named check does what its text says,
or that the requester approved the grant. Those are for the requester to read, before
an entry is added or loosened (`protocol.yaml` `host_declaration.standing_grants`).
