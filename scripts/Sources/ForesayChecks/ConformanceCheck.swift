import Foundation
import Yams

/// Foresay core conformance check.
///
/// Asserts the structural invariant that issue #10 exposed: every terminal of
/// `workflow.branch` must NAME the shape it renders, and every named shape must
/// actually exist, in `core/protocol.yaml` and in `core/grammar.ebnf`.
///
/// WHY THIS EXISTS
///
/// v4.1.0 re-modeled the workflow as a dryrun + traceability gate. That
/// introduced a terminal (`clear_and_reversible`) whose product is NOT a
/// confirmation, while the only shape collection was name-scoped to
/// confirmations and `workflow` never named any collection at all. The gap was
/// therefore structurally invisible: the spec carried a normative MUST ("the
/// run branch MUST end in a report") with no artifact behind it, and nothing
/// could notice. See issue #10.
///
/// The fix is not "add the missing node" but "make the linkage explicit so the
/// next omission is loud". That linkage is `workflow.renders`, and this check
/// is what makes it load-bearing.
///
/// HONEST BOUNDARY
///
/// C0-C4, C6 and C7 check `core/protocol.yaml` and `core/grammar.ebnf` ONLY. C5 (version
/// coherence) additionally reads `VERSION` and the extension spec files listed
/// in `versionCarriers`; it checks their version declarations and nothing else
/// about them.
///
/// The consistency of `docs/*.md` and `extensions/*` is NOT mechanised here.
/// Those are prose and per-host renderings; their only enforcement is a human
/// reading them during review. Do not read a green run as "the docs agree". A
/// file that claims protection it has not mechanised is the shape of the next
/// bug.
///
/// The REVERSE direction is C4, added by issue #11. C1-C3 run workflow to
/// shape; C4 runs shape to workflow, so a shape that no terminal renders can no
/// longer sit in a collection unnoticed. What it does NOT check is whether a
/// collection holds the right *kind* of thing beyond that: a node with a
/// `shape:` template that is rendered satisfies C2 and C4 whatever its content
/// says. C6 and C7 check the obligations listed in this file; an obligation
/// stated only in the protocol's prose is not seen, and whether a host keeps any
/// of them is not checkable here.
public struct ConformanceCheck {
    /// C4 scans every top-level key ending in this suffix. The suffix is
    /// load-bearing, not cosmetic: naming a collection `*_format_shapes`
    /// declares "everything in here is a shape, and every shape in here is
    /// rendered by some workflow terminal". Using the suffix rather than a
    /// hardcoded list means a collection added later is covered the day it
    /// appears.
    static let shapeCollectionSuffix = "_format_shapes"

    /// C3's mapping is DELIBERATELY explicit data, not string inference.
    /// Adding a shape means adding a row here AND a production in grammar.ebnf.
    /// Forgetting either one turns this check red, which is the entire point.
    static let grammarProductions = [
        "confirmation_format_shapes.read": "ReadConfirmation",
        "confirmation_format_shapes.operation": "OperationConfirmation",
        "confirmation_format_shapes.disambiguation": "Disambiguation",
        "report_format_shapes.operation": "OperationReport",
        "report_format_shapes.read_with_notes": "ReadWithNotes",
        "record_format_shapes.pre_confirmed": "PreConfirmedRecord",
        "record_format_shapes.standing_grant": "StandingGrantRecord",
    ]

    /// A rule that requires a line, and the shapes it applies to.
    struct LineRule {
        /// Where the rule's text is.
        let rule: String
        /// The whole line, as the template has it.
        let line: String
        /// The same line in the grammar.
        let nonterminal: String
        /// Must the grammar require it, rather than allow it?
        let required: Bool
        let shapes: [String]

        init(rule: String, line: String, nonterminal: String, required: Bool = false, shapes: [String]) {
            self.rule = rule
            self.line = line
            self.nonterminal = nonterminal
            self.required = required
            self.shapes = shapes
        }
    }

    /// C6's data. C2 only sees that a template is not empty, so a template that
    /// lost a required line, or kept its first word and lost the rest, would
    /// pass it. The list is explicit for the same reason as
    /// `grammarProductions`: a shape added later needs a row here if a line rule
    /// covers it, and nothing derives that from the rule's prose.
    static let lineRules = [
        LineRule(
            rule: "residue.rule",
            line: "[Not operationalized — you confirm this yourself: {residue}]",
            nonterminal: "ResidueLine",
            shapes: [
                "confirmation_format_shapes.read", "confirmation_format_shapes.operation",
                "report_format_shapes.operation", "report_format_shapes.read_with_notes",
            ]),
        LineRule(
            rule: "gate_reason.rule", line: "Not reversible: {reason}", nonterminal: "GateReasonLine",
            required: true,
            shapes: ["confirmation_format_shapes.read", "confirmation_format_shapes.operation"]),
        LineRule(
            rule: "assumption.rule",
            line: "[Assumed: {reading}, because {ground}. Other readings: {alternatives}]",
            nonterminal: "AssumptionLine",
            shapes: ["report_format_shapes.operation", "report_format_shapes.read_with_notes"]),
        LineRule(
            rule: "undo.rule", line: "Undo: {undo}", nonterminal: "UndoLine", required: true,
            shapes: ["report_format_shapes.operation"]),
        LineRule(
            rule: "workflow.clarity.open_parameter", line: "[Chosen: {open_parameters}]",
            nonterminal: "ChosenLine", shapes: ["report_format_shapes.read_with_notes"]),
        LineRule(
            rule: "workflow.clarity.open_parameter", line: "with {parameters}",
            nonterminal: "ParameterList",
            shapes: [
                "confirmation_format_shapes.operation", "report_format_shapes.operation",
                "record_format_shapes.pre_confirmed", "record_format_shapes.standing_grant",
            ]),
        LineRule(
            rule: "record_format_shapes.pre_confirmed.rule", line: #"Pre-confirmed by: "{request_words}""#,
            nonterminal: "RequestWords", required: true, shapes: ["record_format_shapes.pre_confirmed"]),
        LineRule(
            rule: "record_format_shapes.pre_confirmed.rule", line: "Added beyond the request: nothing",
            nonterminal: "'Added beyond the request: nothing'", required: true,
            shapes: ["record_format_shapes.pre_confirmed"]),
        LineRule(
            rule: "host_declaration.incidental_text", line: "[Incidental text: {incidental_text}]",
            nonterminal: "IncidentalLine", shapes: ["record_format_shapes.pre_confirmed"]),
        LineRule(
            rule: "workflow.standing_grant.trace", line: "[Under standing grant: {grant_id}]",
            nonterminal: "GrantLine", shapes: ["report_format_shapes.operation"]),
        LineRule(
            rule: "record_format_shapes.standing_grant.rule", line: "Standing grant: {grant_id}, {grant_date}",
            nonterminal: "GrantId", required: true, shapes: ["record_format_shapes.standing_grant"]),
        LineRule(
            rule: "record_format_shapes.standing_grant.rule", line: "Standing grant: {grant_id}, {grant_date}",
            nonterminal: "Date", required: true, shapes: ["record_format_shapes.standing_grant"]),
        LineRule(
            rule: "workflow.standing_grant.independent_check", line: "[Content check: {content_check}]",
            nonterminal: "ContentCheckLine", shapes: ["record_format_shapes.standing_grant"]),
        LineRule(
            rule: "enforcement.irreversible", line: "Act: {action} on {target}", nonterminal: "Target",
            required: true,
            shapes: ["record_format_shapes.pre_confirmed", "record_format_shapes.standing_grant"]),
        LineRule(
            rule: "enforcement.irreversible", line: "affecting {scope}", nonterminal: "Scope", required: true,
            shapes: ["record_format_shapes.pre_confirmed", "record_format_shapes.standing_grant"]),
        LineRule(
            rule: "record_format_shapes.standing_grant.rule", line: "Conditions met: {conditions}",
            nonterminal: "Conditions", required: true, shapes: ["record_format_shapes.standing_grant"]),
    ]

    /// C7: what each terminal renders, no less and no more. C1-C4 accept any
    /// linkage that is complete, so a run branch linked to a question, which is
    /// issue #10 again, would pass them.
    static let linkage = [
        "clear_and_reversible": [
            "report_format_shapes.operation", "report_format_shapes.read_with_notes",
        ],
        "clear_not_reversible_pre_confirmed": [
            "record_format_shapes.pre_confirmed", "report_format_shapes.operation",
        ],
        "clear_not_reversible_standing_grant": [
            "record_format_shapes.standing_grant", "report_format_shapes.operation",
        ],
        "clear_and_not_reversible": [
            "confirmation_format_shapes.read", "confirmation_format_shapes.operation",
            "report_format_shapes.operation", "report_format_shapes.read_with_notes",
        ],
        "leading_reading_and_reversible": [
            "report_format_shapes.operation", "report_format_shapes.read_with_notes",
        ],
        "not_clear": ["confirmation_format_shapes.disambiguation"],
    ]

    /// C7: the closed lists the branches are decided by, and their members.
    static let closedLists = [
        ("workflow.reversible.tests", ["RV1", "RV2", "RV3"]),
        ("workflow.leading_reading.grounds", ["LR1", "LR2", "LR3"]),
        ("workflow.pre_confirmed.conditions", ["PC1", "PC2", "PC3"]),
        ("enforcement.evidence", ["EN1", "EN2", "EN3", "EN4"]),
        ("workflow.standing_grant.conditions", ["SG1", "SG2", "SG3", "SG4", "SG5"]),
    ]

    /// C7: texts other parts of the protocol point to or depend on. Only their
    /// presence is checked; a text that says the opposite of what it should is
    /// for a reader to find.
    static let requiredTexts = [
        "enforcement.irreversible", "enforcement.evidence_is_closed", "enforcement.audit",
        "confirmation_format_shapes.operation.rule",
        "workflow.properties.clarity", "workflow.properties.reversible",
        "workflow.properties.leading_reading", "workflow.properties.pre_confirmed",
        "workflow.properties.standing_grant",
        "workflow.pre_confirmed.definition", "workflow.standing_grant.definition",
        "workflow.unit", "workflow.clarity.definition", "workflow.clarity.live_reading",
        "workflow.reversible.uncertain", "workflow.leading_reading.limit",
        "workflow.pre_confirmed.delegation", "requester.definition",
        "host_declaration.rule", "host_declaration.reversible_operations",
        "host_declaration.ordinary_cost", "host_declaration.undo_window",
        "host_declaration.compensation", "host_declaration.pre_confirmable_acts",
        "host_declaration.standing_grants", "host_declaration.profile", "host_declaration.precedence",
        "workflow.standing_grant.independent_check", "workflow.standing_grant.revocation",
        "workflow.standing_grant.delegation",
    ]

    struct VersionCarrier {
        let path: String
        /// A regular expression with one capture group.
        let header: String
        let hasMetaVersion: Bool
    }

    /// C5: every file that declares a version must agree with VERSION. A
    /// per-file header maintained by remembering drifts every time VERSION
    /// moves and the editor isn't in that file; it happened six times in two
    /// issues (#15) before this list existed. The list is deliberately
    /// EXPLICIT, not a directory scan: a file may carry a historical version
    /// claim that must stay stale. Adding a new spec file with a version header
    /// means adding a row here.
    static let versionCarriers = [
        VersionCarrier(path: "core/protocol.yaml", header: yamlHeader, hasMetaVersion: true),
        VersionCarrier(path: "core/grammar.ebnf", header: ebnfHeader, hasMetaVersion: false),
        VersionCarrier(path: "extensions/relational/protocol.yaml", header: yamlHeader, hasMetaVersion: true),
        VersionCarrier(path: "extensions/relational/grammar.ebnf", header: ebnfHeader, hasMetaVersion: false),
        VersionCarrier(path: "extensions/relational/dictionary.yaml", header: yamlHeader, hasMetaVersion: true),
        VersionCarrier(path: "extensions/claude-code/protocol.yaml", header: yamlHeader, hasMetaVersion: true),
        VersionCarrier(path: "extensions/claude-code/grammar.ebnf", header: ebnfHeader, hasMetaVersion: false),
        VersionCarrier(path: ".claude-plugin/plugin.json", header: jsonVersion, hasMetaVersion: false),
    ]
    private static let jsonVersion = #"^\s*"version":\s*"([^"]+)""#
    private static let yamlHeader = #"^# Version:\s*(\S+)"#
    private static let ebnfHeader = #"^\s*\*\s*Version:\s*(\S+)"#

    let root: URL
    let document: Node
    /// core/grammar.ebnf without its comments.
    let grammar: String

    public init(root: URL) throws {
        self.root = root
        let text = try readText(root.appendingPathComponent("core/protocol.yaml"))
        guard let document = try parseYAML(text, name: "core/protocol.yaml") else {
            throw CheckError(description: "core/protocol.yaml is empty")
        }
        self.document = document
        grammar = try readText(root.appendingPathComponent("core/grammar.ebnf"))
            .replacing(/\/\*(?:[^*]|\*(?!\/))*\*\//, with: "")
    }

    public func run() throws -> CheckResult {
        let branch = document.resolve("workflow.branch")?.sortedKeys ?? []
        let renders = document.resolve("workflow.renders")
        let (shapeFailures, referenced) = checkNamedShapes(renders)
        let version = try readText(root.appendingPathComponent("VERSION"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let failures = try checkFloor(branch)
            + checkLinkage(branch: branch, renders: renders)
            + shapeFailures
            + checkGrammar(referenced)
            + checkEveryShapeRendered(referenced)
            + checkVersions(version)
            + Self.lineRules.flatMap(checkLines)
            + checkReachable()
            + checkObligations(renders)
        let carriers = Self.versionCarriers.count
        return CheckResult(
            failures: failures,
            summary: """
                ✓ foresay conformance: PASS (\(branch.count) workflow terminals, \
                \(Set(referenced).count) shapes linked, \(carriers) version carriers at \(version))
                  Scope: core/ linkage (C0-C4, C6, C7) + version coherence (C5). \
                docs/ prose consistency is NOT checked here.
                """
        )
    }

    /// C0: floor. Without this, `branch: {}` + `renders: {}` satisfies C1
    /// vacuously and C2/C3 iterate nothing, so a protocol that deleted its
    /// whole workflow would pass. An empty check is not a passing check.
    private func checkFloor(_ branch: [String]) -> [String] {
        guard branch.isEmpty else { return [] }
        return [
            "C0: `workflow.branch` is empty or missing. There is nothing to "
                + "check, which is a failure, not a pass."
        ]
    }

    /// C1: branch and renders agree, both directions.
    private func checkLinkage(branch: [String], renders: Node?) -> [String] {
        guard let renders else {
            let detail = branch.isEmpty
                ? "" : "\n     branch terminals with no renders entry: \(quotedList(branch))"
            return [
                "C1: `workflow.renders` is missing entirely. The workflow names no "
                    + "shape collection, so a terminal can require an artifact that does "
                    + "not exist and nothing notices. That is issue #10." + detail
            ]
        }
        let keys = renders.sortedKeys
        let missing = branch.filter { !keys.contains($0) }
        let extra = keys.filter { !branch.contains($0) }
        return (missing.isEmpty
            ? [] : ["C1: branch terminals with no `renders` entry: \(quotedList(missing))"])
            + (extra.isEmpty
                ? [] : ["C1: `renders` entries with no matching branch terminal: \(quotedList(extra))"])
    }

    /// C2: every named shape exists and carries a template. Also returns the
    /// shapes that were named.
    private func checkNamedShapes(_ renders: Node?) -> (failures: [String], referenced: [String]) {
        let entries = (renders?.sortedKeys ?? []).map { ($0, shapePaths(renders?.value($0))) }
        let failures = entries.flatMap { key, paths -> [String] in
            guard let paths else {
                return [
                    "C2: `workflow.renders.\(key)` must be a dotted path string or "
                        + "a list of them."
                ]
            }
            guard !paths.isEmpty else {
                return [
                    "C2: `workflow.renders.\(key)` is empty — every terminal renders "
                        + "at least one shape."
                ]
            }
            return paths.compactMap { checkShape($0, namedBy: key) }
        }
        return (failures, entries.flatMap { $0.1 ?? [] })
    }

    private func checkShape(_ path: String, namedBy key: String) -> String? {
        guard let node = document.resolve(path) else {
            return "C2: `workflow.renders.\(key)` names `\(path)`, which does "
                + "not exist in protocol.yaml."
        }
        let shape = node.value("shape")?.text ?? ""
        guard shape.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return "C2: `\(path)` has no non-empty `shape:` template "
            + "(named by `workflow.renders.\(key)`)."
    }

    /// A renders entry is one dotted path or a list of them.
    private func shapePaths(_ node: Node?) -> [String]? {
        if let text = node?.text { return [text] }
        guard let items = node?.sequence else { return nil }
        let texts = items.compactMap(\.text)
        return texts.count == items.count ? texts : nil
    }

    /// C3: every named shape has a grammar production.
    private func checkGrammar(_ referenced: [String]) throws -> [String] {
        try Set(referenced).sorted().compactMap { path in
            guard let production = Self.grammarProductions[path] else {
                return "C3: `\(path)` has no entry in grammarProductions. Add the "
                    + "mapping here and the production in core/grammar.ebnf — a shape "
                    + "the grammar cannot express is only half-specified."
            }
            guard try !definesProduction(production) else { return nil }
            return "C3: `\(path)` maps to production `\(production)`, which is not "
                + "defined in core/grammar.ebnf."
        }
    }

    /// `\s*` not `\s+`: the grammar pads `::=` into a column, but an unpadded
    /// `Name::=` is still a definition. Anchoring at ^ plus the whole name keeps
    /// a longer name (OperationReportExtra) from matching a shorter one.
    private func definesProduction(_ name: String) throws -> Bool {
        try grammar.contains(Regex("^\(name)\\s*::=").anchorsMatchLineEndings())
    }

    /// C4: every shape in a shapes collection is rendered by some terminal. The
    /// reverse of C1-C3. Without it, an entry can sit in a collection named for
    /// shapes while being neither a shape nor rendered by anything, and nothing
    /// notices, which is what `residue` did until #11.
    private func checkEveryShapeRendered(_ referenced: [String]) -> [String] {
        let suffix = Self.shapeCollectionSuffix
        return document.sortedKeys.filter { $0.hasSuffix(suffix) }.flatMap { name -> [String] in
            guard let collection = document.value(name), collection.mapping != nil else {
                return ["C4: `\(name)` ends in `\(suffix)` but is not a mapping of shapes."]
            }
            return collection.sortedKeys.map { "\(name).\($0)" }
                .filter { !referenced.contains($0) }
                .map {
                    "C4: `\($0)` sits in a `*\(suffix)` "
                        + "collection, but no workflow terminal renders it. Either a "
                        + "terminal must name it in `workflow.renders`, or it is not a "
                        + "shape and does not belong in a collection named for shapes."
                }
        }
    }

    /// C6: every line rule has text, and every shape it applies to has the line,
    /// in the template and in the grammar.
    private func checkLines(_ rule: LineRule) throws -> [String] {
        guard !isBlank(rule.rule) else {
            return ["C6: the rule `\(rule.rule)` is missing or empty."]
        }
        return try rule.shapes.flatMap { path -> [String] in
            let template = (document.resolve("\(path).shape")?.text ?? "").split(separator: "\n")
            let inTemplate = template.contains { $0.trimmingCharacters(in: .whitespaces) == rule.line }
            let inGrammar = try mentions(rule, in: productionBody(of: path))
            return [
                inTemplate ? nil : "C6: `\(path)` has no line `\(rule.line)`, which `\(rule.rule)` requires.",
                inGrammar
                    ? nil
                    : "C6: the production for `\(path)` has no \(rule.required ? "required " : "")"
                        + "\(rule.nonterminal), or it is not defined; `\(rule.rule)` requires it.",
            ].compactMap { $0 }
        }
    }

    /// Does a production contain the line: not in a comment, defined, and, where
    /// the rule requires it, not inside `[...]` or `{...}`?
    private func mentions(_ rule: LineRule, in body: String) throws -> Bool {
        guard rule.nonterminal.first != "'" else { return body.contains(rule.nonterminal) }
        let searched = rule.required ? withoutOptionalParts(body) : body
        let names = searched.split { !($0.isLetter || $0.isNumber || $0 == "_") }.map(String.init)
        return try names.contains(rule.nonterminal) && definesProduction(rule.nonterminal)
            && definitionHasLine(rule)
    }

    /// The nonterminal of a whole line starts with the line's fixed words.
    private func definitionHasLine(_ rule: LineRule) throws -> Bool {
        guard rule.nonterminal.hasSuffix("Line") else { return true }
        let fixed = rule.line.prefix { $0 != "{" }.trimmingCharacters(in: .whitespaces)
        return try definition(of: rule.nonterminal).contains(fixed)
    }

    /// C6: a shape that no alternative of its collection leads to cannot be rendered.
    private func checkReachable() throws -> [String] {
        try Self.grammarProductions.sorted { $0.key < $1.key }.compactMap { path, name in
            let collection = path.split(separator: "_").first.map { $0.prefix(1).uppercased() + $0.dropFirst() } ?? ""
            let names = try definition(of: collection).split { !($0.isLetter || $0.isNumber) }.map(String.init)
            return names.contains(name)
                ? nil : "C6: `\(collection)` in core/grammar.ebnf has no alternative `\(name)` for `\(path)`."
        }
    }

    /// Removes `[...]` and `{...}`, innermost first.
    private func withoutOptionalParts(_ body: String) -> String {
        let shorter = body.replacing(/\[[^\[\]]*\]|\{[^{}]*\}/, with: " ")
        return shorter == body ? body : withoutOptionalParts(shorter)
    }

    /// C7: every terminal renders exactly what it owes, the closed lists are
    /// whole, and the texts the branches depend on are there.
    private func checkObligations(_ renders: Node?) -> [String] {
        let linkage = Self.linkage.sorted { $0.key < $1.key }.compactMap { terminal, expected -> String? in
            let rendered = shapePaths(renders?.value(terminal)) ?? []
            return Set(rendered) == Set(expected)
                ? nil
                : "C7: `workflow.renders.\(terminal)` is \(quotedList(rendered)), expected \(quotedList(expected))."
        }
        let lists = Self.closedLists.flatMap { path, members -> [String] in
            let items = document.resolve(path)?.sequence.map(Array.init) ?? []
            let found = items.map { $0.value("id")?.text ?? "None" }
            guard found == members else {
                return ["C7: `\(path)` has \(quotedList(found)), expected \(quotedList(members))."]
            }
            return items.filter { isBlank($0.value("rule") ?? $0.value("ask")) }.map {
                "C7: `\(path)` \($0.value("id")?.text ?? "None") has neither `rule` nor `ask`."
            }
        }
        let texts = Self.requiredTexts.filter(isBlank).map { "C7: `\($0)` is missing or empty." }
        let terminals = (document.resolve("workflow.branch")?.sortedKeys ?? [])
            .filter { isBlank("workflow.branch.\($0)") }.map { "C7: `workflow.branch.\($0)` is empty." }
        let audit = document.resolve("enforcement.audit")?.text ?? ""
        let evidence = Self.closedLists.first { $0.0 == "enforcement.evidence" }?.1 ?? []
        let unaudited = evidence.filter { !audit.contains($0) }.map {
            "C7: `enforcement.audit` does not mention \($0)."
        }
        return linkage + lists + texts + terminals + unaudited
    }

    private func isBlank(_ path: String) -> Bool {
        isBlank(document.resolve(path))
    }

    private func isBlank(_ node: Node?) -> Bool {
        (node?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The right-hand side of a shape's production: up to the next definition.
    private func productionBody(of path: String) throws -> String {
        try Self.grammarProductions[path].map(definition) ?? ""
    }

    private func definition(of name: String) throws -> String {
        let start = try Regex("^\(name)\\s*::=").anchorsMatchLineEndings()
        guard let match = grammar.firstMatch(of: start) else { return "" }
        let rest = grammar[match.range.upperBound...]
        let end = rest.firstRange(of: /\n\s*\n|\n\w+\s*::=/)?.lowerBound ?? rest.endIndex
        return String(rest[..<end])
    }

    /// C5: version coherence. VERSION is the single source of truth; every
    /// header and meta.version must equal it.
    private func checkVersions(_ version: String) throws -> [String] {
        try Self.versionCarriers.flatMap { carrier -> [String] in
            let url = root.appendingPathComponent(carrier.path)
            guard exists(url) else {
                return ["C5: `\(carrier.path)` is listed in versionCarriers but does not exist."]
            }
            let text = try readText(url)
            let header = try checkHeader(carrier, text: text, version: version)
            let meta = try carrier.hasMetaVersion
                ? checkMetaVersion(carrier, text: text, version: version) : nil
            return [header, meta].compactMap { $0 }
        }
    }

    private func checkHeader(_ carrier: VersionCarrier, text: String, version: String) throws -> String? {
        let match = try text.firstMatch(of: Regex(carrier.header).anchorsMatchLineEndings())
        guard let found = match?.output[1].substring else {
            return "C5: `\(carrier.path)` has no version header matching its pattern."
        }
        return found == version
            ? nil : "C5: `\(carrier.path)` header says \(found), VERSION says \(version)."
    }

    private func checkMetaVersion(
        _ carrier: VersionCarrier, text: String, version: String
    ) throws -> String? {
        let found = try parseYAML(text, name: carrier.path)?.resolve("meta.version")?.text ?? "None"
        return found == version
            ? nil : "C5: `\(carrier.path)` meta.version says \(found), VERSION says \(version)."
    }
}
