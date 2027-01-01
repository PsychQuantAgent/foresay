# Foresay Implementation Guide

A practical guide for implementing the Foresay Confirmation Protocol in AI systems.

---

## Quick Start

### What is Foresay?

Foresay is a **host-agnostic confirmation protocol** for human-AI communication. The AI first works out what it would do, rendered as a *function* (the operation) over *arguments* (what it acts on). An act that cannot be undone is shown to the user, who verifies it before it runs, unless the request itself or a standing grant already said yes to it; one that can be undone runs and is reported.

Foresay is organized as a host-agnostic `core/` plus per-host `extensions/`. The examples in this guide use the **relational extension** (`extensions/relational/`) — SQL-style data queries, the canonical extension and the protocol's original special case. It is how Foresay reaches what SQL reaches without the user writing SQL: the pipeline format renders the query explicitly, and `extensions/relational/semantics.md` cites relational algebra for what it means. The same confirmation workflow applies to every host.

### 5-Minute Example

**User says**: "Mark customers inactive if they haven't bought since June 1, 2024"

**Your AI should respond**:

```
I will perform:

UPDATE on Customers
with status = 'inactive'
where last_purchase_date < '2024-06-01'

This will affect approximately 1,247 records.
Not reversible: no copy of the old status values exists.

Proceed?
```

**User confirms**: "Yes"

**AI executes** and reports:

```
Done:

UPDATE on Customers
with status = 'inactive'
affected 1,239 rows

Undo: not possible, the old status values were not saved
```

A request that can be undone and has one meaning, such as "show revenue by region
for November 2024", gets no question at all: it runs, and the result is the report.

---

## When to Use Foresay

Foresay is a **dryrun + traceability gate**: the AI renders what it would do, then routes on two properties — `clarity` (do all readings come to the same operation?) and `reversible` (is a mistake recoverable?).

- **Ambiguous** (`¬clarity`) → disambiguate with the user.
- **Ambiguous, but the user's own words favor one reading and it is reversible** → run that reading, then report it with the assumption.
- **Clear but not reversible** (irreversible, expensive, or externally-visible) → present a confirmation to approve.
- **Clear, not reversible, but pre-confirmed by the request itself** (the request names the act, the payload adds nothing the user has not seen, and the act is on the host's list of acts a request may pre-confirm) → write the record, run, then report. This is not inferred intent: a request whose readings come to different operations is ambiguous, not pre-confirmed.
- **Clear, not reversible, not pre-confirmed, but covered by a standing grant** the user gave in advance → test every condition of the grant, write the record, run, then report and name the grant.
- **Clear and reversible** → *traceable* — run directly, then report what was done and how to undo it.

So "skip the confirmation" is not prose advice — it is the `clear ∧ reversible → run` branch. A precise, recoverable request runs without a gate; an ambiguous or irreversible one does not.

---

## Core Workflow

```
DRYRUN   given a request, render "what I would do" (a function over
         arguments) without committing — and read two properties off it:
            clarity     — do all live readings come to the same operation?
            reversible  — RV1 nothing delivered, RV2 ordinary cost,
                          RV3 undo named and checked; unsure = no

BRANCH
   ¬clarity              → DISAMBIGUATE → re-dryrun
     └─ one reading has a ground, and it is reversible → RUN → REPORT with the assumption
   clarity ∧ ¬reversible → CONFIRM → await → execute / iterate
     └─ request names the act, nothing unseen added → RECORD → RUN → REPORT   ("pre-confirmed")
     └─ a standing grant covers it, every condition holds → RECORD → RUN → REPORT with the grant
   clarity ∧ reversible  → RUN → REPORT          ("traceable")
                                  └─ format: see "Report Format Specification"
```

### Compact Rendering

The whole branch logic in one block, for an adopter to show a user before the
detailed shapes below. It is a rendering of `workflow`, `enforcement`, and
`residue` in [`core/protocol.yaml`](../core/protocol.yaml), not a new rule. Replace
`<version>` with the content of [`VERSION`](../VERSION).

```
adopt(protocol = foresay <version>)
  scope: all subsequent operations, one act at a time
  branch:
    not clear            -> disambiguate; then re-dryrun
      but one reading leads, and it is reversible
                         -> run that reading, report it with the assumption
    clear + irreversible -> render confirmation (action / target / parameters /
                            estimated scope / why it is not reversible),
                            wait for the user, then execute and report, or iterate
      but pre-confirmed  -> write the record, run, report actual scope afterwards
      or under a grant   -> test its conditions, write the record, run,
                            report actual scope and the grant
    clear + reversible   -> run directly, report actual scope and the undo
                            (for a read, the result is the report)
  clear: every live reading comes to the same operation; likelihood is not used
  a reading leads: only one is supported by the request's wording, by something
                 the requester said earlier, or by a default they chose
                 (a dictionary's recommendation does not count)
  reversible: all three hold; one that cannot be answered counts as failed
    RV1 nothing delivered  nothing sent or published to anyone else, nobody given
                           access to content they did not have, and no
                           outside process set off that the undo does not reverse
    RV2 ordinary cost      within what the adopter declared as ordinary
    RV3 verified undo      the undo is named, and checked, before the run, and
                           lasts long enough to be used
  before an irreversible run, on record, one per execution: the confirmation
                 and its answer, or a tool-level approval for this execution,
                 or the record of the pre-confirming words or the grant
  requester: a human; an agent's assent confirms nothing
  pre-confirmed: the act is on the adopter's closed list of acts a request
                 may pre-confirm (by default, no act whose payload reaches
                 anyone other than the requester), and the request itself,
                 not a relayed approval, meets all three:
    PC1 clarity          the request is clear, as above
    PC2 named act        the request names the irreversible act itself
    PC3 no excess        the payload adds nothing unspecified or unseen
  grant: given by the user in advance, in the host profile, for one named act;
                 the act serves work the user asked for, and "ask me" or "wait"
                 prevails over it; an irreversible act it sets off needs a
                 grant too, and no grant accepts more than ordinary cost;
                 a condition that cannot be determined does not hold; content
                 that reaches others is checked by someone other than its author,
                 unless the grant says why not and the act allows it
  residue: intent that cannot be operationalized is stated explicitly,
           never silently dropped
```

---

## Confirmation Format Specification

### Query Confirmation

A query of ordinary cost runs directly. Use this format for one that is clear but
costs more than you declared as ordinary:

```
I understand you want:

transform {source_table} to {result_name}
as {column1}, {column2}, ...
[grouped by {dimension1}, {dimension2}, ...]
[where {condition1} and {condition2} ...]
[ordered by {column} {asc|desc}]
[limit {n}]

Not reversible: {reason}
[Not operationalized — you confirm this yourself: {residue}]

Is this correct?
```

**Example**:

```
I understand you want:

transform ClickLog to ClicksPerUser
as user_id, count(*) as clicks
grouped by user_id
where date >= '2015-01-01'

Not reversible: this scans about 40 TB and costs about US$200, which cannot be
refunded.

Is this correct?
```

### Operation Confirmation

Use this format for data modifications:

```
I will perform:

{ACTION} on {target}
with {parameters}

This will affect approximately {N} records.
Not reversible: {reason}

Proceed?
```

**Example**:

```
I will perform:

UPDATE on Customers
set status = 'inactive'
where last_purchase_date < '2024-06-01'

This will affect approximately 1,247 records.
Not reversible: no copy of the old status values exists.

Proceed?
```

### Disambiguation Format

Use this when multiple interpretations exist:

```
"{ambiguous_term}" could mean:

1. {interpretation_1} (Recommended)
   → {brief_explanation}

2. {interpretation_2}
   → {brief_explanation}

3. {interpretation_3}
   → {brief_explanation}

Which do you mean?
```

**Example**:

```
"High-value customer" could mean:

1. RFM Score >= 4 in all dimensions (Recommended)
   → Based on Recency, Frequency, Monetary analysis

2. Annual spending > $10,000
   → Pure revenue-based definition

3. Top 10% by lifetime value
   → Relative ranking approach

Which do you mean?
```

---

## Report Format Specification

A confirmation comes *before* the run and asks for assent. A **report** comes
*after* the run and asks for nothing. Every operation that runs gets one; where the
confirmation was skipped, it is all the user sees.

### Operation Report

Use this after every operation, confirmed or not:

```
Done:

{action} on {target}
with {parameters}
affected {actual_scope}

Undo: {undo}
[Under standing grant: {grant_id}]
[Assumed: {reading}, because {ground}. Other readings: {alternatives}]
[Not operationalized — you confirm this yourself: {residue}]
```

**Example**:

```
Done:

UPDATE on Orders
with status = 'reconciled'
affected 312 rows

Undo: write back the saved order_id and old status
```

**State the undo.** Where the gate was skipped, it was because the act could be
undone, so say how. After an irreversible act, write "not possible" and why,
"not verified" if an undo may exist, or the step and its deadline where one exists
all the same. The Assumed line appears
only when the run took a leading reading.

**Report the actual extent, not the estimate.** The operation confirmation says
"this will affect approximately {N}" — a prediction made before the fact. The
report states what really happened. Echoing the prediction back is not a trace,
and the trace is the entire reason a gate could be skipped.

### A query with nothing to add has no report

Its result *is* its report — the rows come back, and the human sees them. Add a
line after the result only for what it does not show: a value you chose, an
assumption, or residue.
Otherwise nothing further is rendered. This absence is deliberate and stated: until v4.2.0
the protocol required a report on the run branch while defining no report format
at all, and the gap survived precisely because nothing named it.

---

## Disambiguation Patterns

### Time References

| User Says | Possible Interpretations |
|-----------|-------------------------|
| "last month" | Calendar month vs Rolling 30 days |
| "recently" | Last 7 days vs Last 30 days vs Today |
| "this year" | Calendar YTD vs Rolling 365 days |
| "Q1" | Calendar Q1 vs Fiscal Q1 |

**Implementation**: Ask when time is mentioned without explicit dates, unless the user has said which reading they use. Then a query runs on that reading and states it.

### Business Terms

Common ambiguous business terms:

| Term | Possible Meanings |
|------|-------------------|
| "sales" | Revenue amount vs Unit count |
| "customer" | Account vs Individual |
| "active" | Recent purchase vs Has subscription |
| "churn" | Canceled vs Inactive period |

**Implementation**: Maintain a dictionary of business terms with their possible definitions. See `dictionary.yaml`.

### Implicit Aggregations

When users say "show X by Y", the aggregation is often implicit:

| User Says | Implicit Aggregation |
|-----------|---------------------|
| "order amounts by region" | sum(amount)? average(amount)? |
| "customers by segment" | count(customers)? sum(revenue)? |

**Implementation**: Ask when more than one aggregation makes sense, and always show the one that was used.

---

## Integration Examples

### Python Implementation Sketch

```python
class ForesayConfirmation:
    def __init__(self, dictionary_path="dictionary.yaml"):
        self.dictionary = self.load_dictionary(dictionary_path)
        self.user_defaults = self.load_user_defaults()  # set or chosen by the user

    def process_request(self, request: str, conversation: list[str]) -> dict:
        """Dryrun one act, then branch on clarity x reversibility.

        Split a request with several acts first, and call this once per act.
        """

        # DRYRUN: render "what I would do" without committing
        parsed = self.parse_intent(request)

        # clarity — do all live readings come to the same operation?
        ambiguities = self.find_ambiguities(parsed)
        if ambiguities:
            # a reading the user's own words support, and that can be undone
            # -> run it, and say what was assumed
            leading = self.find_leading_reading(
                ambiguities, request, conversation, self.user_defaults)
            if leading and self.is_reversible(leading["parsed"]):
                result = self.execute(leading["parsed"])
                return {
                    "type": "report",
                    "done": self.format_report(leading["parsed"], result,
                                               assumed=leading),
                }
            # not clear -> disambiguate, then re-dryrun
            return {
                "type": "disambiguation",
                "term": ambiguities[0]["term"],
                "options": ambiguities[0]["options"]
            }

        # reversible — RV1, RV2, RV3; a test that cannot be answered is False
        if self.is_reversible(parsed):
            # clear AND reversible -> traceable: run directly, then report
            result = self.execute(parsed)
            return {
                "type": "report",
                "done": self.format_report(parsed, result),  # actual extent, and the undo
            }

        # clear, NOT reversible, but the request itself confirms the act
        # (names it, the payload adds nothing unseen, and the act is on the
        # host's list)
        # -> write the record, run, then report
        if self.is_pre_confirmed(parsed, request):
            self.write_record(parsed, request)
            result = self.execute(parsed)
            return {"type": "report", "done": self.format_report(parsed, result)}

        # a grant the user gave in advance covers the act, and every condition
        # holds for this run -> write the record, run, then report
        # The profile is read and validated again for each act. SG2: the act
        # serves this request, and the request does not say to ask or to wait.
        grant = self.find_standing_grant(parsed, self.load_valid_profile())
        if (grant and self.serves_request(parsed, request)
                and self.all_conditions_hold(grant, parsed)):  # unsure = False
            self.write_record(parsed, grant)
            result = self.execute(parsed)
            return {"type": "report",
                    "done": self.format_report(parsed, result, grant=grant)}

        # clear but NOT reversible -> confirm, await the user, then execute
        return {
            "type": "confirmation",
            "foresay": self.format_confirmation(parsed),
            "affects": self.estimate_scope(parsed)
        }

    def format_confirmation(self, parsed: dict) -> str:
        """Format parsed intent as Foresay confirmation string."""
        lines = [f"transform {parsed['source']} to {parsed['target']}"]
        lines.append(f"as {', '.join(parsed['columns'])}")

        if parsed.get('group_by'):
            lines.append(f"grouped by {', '.join(parsed['group_by'])}")
        if parsed.get('where'):
            lines.append(f"where {parsed['where']}")
        if parsed.get('order_by'):
            lines.append(f"ordered by {parsed['order_by']}")
        if parsed.get('limit'):
            lines.append(f"limit {parsed['limit']}")
        # required: which of RV1, RV2, RV3 failed, in words
        lines.append(f"Not reversible: {parsed['gate_reason']}")

        return '\n'.join(lines)
```

### Prompt Engineering Guidelines

When using LLMs to implement Foresay, include these instructions:

```
## Foresay Confirmation Protocol

When users request data or operations:

1. DRYRUN first, one act at a time — render "what I would do" as a function
   over arguments, WITHOUT executing. Read two properties off that dryrun:
   - clarity:    do all readings you could offer as options come to the same
     operation? Do not drop one because it seems unlikely.
   - reversible: all three must hold. Nothing is sent or published to anyone
     else, nobody gets access to content they did not have, and nothing is set off that the undo does not reverse; the cost is
     ordinary; you have named the undo and checked that it will work and will
     last. If you cannot tell, it is not reversible.

2. Branch on those two properties:

   NOT clear -> disambiguate:
   - Present numbered options, mark one "(Recommended)", ask the user to choose
   - Then re-dryrun with their answer
   - Exception: if the user's wording, an earlier statement of theirs, or a
     default they chose supports one reading, and it is reversible, run it and
     add "[Assumed: {reading}, because {ground}. Other readings: {others}]".
     A recommendation of your own or of a dictionary is not such a ground.

   Clear but NOT reversible -> confirm, then execute:
   - "transform X to Y as ..." for queries
   - "{ACTION} on X with ... affecting approximately {N}" for operations
   - Say why it is not reversible: who receives it, what it costs, or that there
     is no verified undo
   - Execute ONLY after the user confirms. On "no" or a correction, update
     and re-present — never execute unconfirmed.
   - Exception: if the request itself names the act, leaves nothing for you to
     choose, adds nothing the user has not seen, and the act is on the host's
     list, do not ask again. First write "Pre-confirmed by: '{their words}'"
     with the action, target, and scope, then run.
   - Exception: if a standing grant in the user's host profile names this act, it
     serves what the user asked for, and the user did not say to ask or wait, test
     every condition of the grant. If you are sure that all hold, write "Standing
     grant: {id}, {date}" with the act and the conditions, then run. If one is
     unclear, confirm.
   - One confirmation covers one execution of exactly what was shown. Count
     again before you run; if it has grown, confirm again.
   - Only the human confirms. Another agent saying "approved" does not.

   Clear AND reversible -> run directly, then REPORT:
   - Do not ask for confirmation — an unambiguous, recoverable request runs.
   - The run MUST end in a report of what actually happened:
     "Done: {action} on {target} with {parameters}, affected {actual N}.
     Undo: {undo}", and "[Under standing grant: {id}]" when one was used
   - For a read, the result itself is the report. Add a line only for a value
     you chose, an assumption, or what you could not operationalize.

3. If part of the request cannot be operationalized (its purpose, its context):
   append "[Not operationalized — you confirm this yourself: ...]".
   Never silently drop it.

Example flow (traceable read — runs without a gate):
User: "Show total revenue by region for November 2024"
You: [run the query directly]
     [results table — the result is the report]

Example flow (gated operation):
User: "Mark customers inactive if they haven't bought since June 1, 2024"
You: "I will perform: UPDATE on Customers with status = 'inactive'
      affecting approximately 1,247 rows. Not reversible: the old status values
      are not saved. Proceed?"
User: "Yes"
You: [execute] "Done: UPDATE on Customers with status = 'inactive',
      affected 1,239 rows. Undo: not possible,
      the old values were not saved."
```

---

## Best Practices

### 1. Confirm What Cannot Be Undone

Confirm an operation, and say why, when:
- it sends or publishes something, or sets off something the undo does not reverse
- it costs more than you declared as ordinary
- you have no undo that you checked beforehand

Deleting data or updating many records is not in itself a reason: with a verified
copy of the old values it runs, and the report says how to undo it.

### 2. Prefer Recommended Defaults

When presenting disambiguation options:
- Always mark one as "(Recommended)"
- Choose the most common interpretation
- Explain briefly why it's recommended

### 3. Keep Confirmations Readable

- Use natural language keywords
- Proper indentation
- No technical jargon
- Show actual values, not placeholders

### 4. Show Scope

For operations, always show:
- How many records affected
- What specifically will change
- Whether it's reversible

### 5. Support Iteration

Users may say:
- "Yes" → Execute
- "No" → Ask what's wrong
- "Almost, but..." → Update and re-confirm
- "Add also..." → Incorporate and re-confirm

---

## Configuration Files

### Dictionary (`extensions/relational/dictionary.yaml`)

Each extension carries its host vocabulary. The relational extension defines business terms and their interpretations:

```yaml
business_terms:
  high_value_customer:
    term: "high-value customer"
    definitions:
      - name: "RFM-based"
        condition: "rfm_r >= 4 AND rfm_f >= 4 AND rfm_m >= 4"
        recommended: true
      - name: "Revenue-based"
        condition: "annual_revenue > 10000"
```

### Protocol (`core/protocol.yaml` + `extensions/relational/protocol.yaml`)

The host-agnostic `core/protocol.yaml` defines the confirmation-format shapes and the disambiguation taxonomy; `extensions/relational/protocol.yaml` defines the concrete relational formats and triggers:

```yaml
confirmation_formats:
  query:
    template: |
      transform {source} to {target}
      as {operations}
      ...

disambiguation_triggers:
  - trigger: "time references"
    examples: ["last month", "recently"]
```

---

### Host profile (`core/host-profile.md`)

What a host declares in advance, including standing grants, as data that can be
checked. It stays on the host's machine. Validate it before use; a profile that fails
grants nothing:

```bash
swift run --package-path scripts foresay-check profile my-profile.yaml --root .
```

---

## Troubleshooting

### User keeps saying "no"

- Your interpretation may be fundamentally wrong
- Ask: "I'm having trouble understanding. Could you describe what you're looking for differently?"

### Ambiguity not detected

- Expand your dictionary with more terms
- Add domain-specific business vocabulary
- Log unrecognized terms for future improvement

### Confirmation too verbose

- Focus on changed/filtered elements
- Use defaults for common patterns
- Only show what's non-obvious

---

*Version 1.0 | 2025-12-24*
