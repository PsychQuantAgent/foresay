import Foundation
import Testing

@testable import ForesayChecks

/// The repository this package sits in.
private let repository = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()

/// A copy of the files the checks read, with one text replaced, so that each
/// test breaks exactly one thing.
private func mutated(
    _ path: String, _ old: String, _ new: String, body: (URL) throws -> Void
) throws {
    let files = FileManager.default
    let root = files.temporaryDirectory.appendingPathComponent("foresay-\(UUID().uuidString)")
    try files.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? files.removeItem(at: root) }
    for name in ["VERSION", "core", "extensions", "00_principles", ".claude-plugin"] {
        try files.copyItem(
            at: repository.appendingPathComponent(name), to: root.appendingPathComponent(name))
    }
    let target = root.appendingPathComponent(path)
    let text = try String(contentsOf: target, encoding: .utf8)
    try #require(text.contains(old), "\(path) does not contain the text to replace")
    try text.replacingOccurrences(of: old, with: new).write(to: target, atomically: true, encoding: .utf8)
    try body(root)
}

@Suite struct ConformanceCheckTests {
    @Test func repositoryPasses() throws {
        #expect(try ConformanceCheck(root: repository).run().failures == [])
    }

    @Test(arguments: [
        ("core/protocol.yaml", "\n  branch:\n", "\n  branches:\n", "C0:"),
        ("core/protocol.yaml", "\n  renders:\n", "\n  rendered:\n", "C1: `workflow.renders` is missing entirely"),
        ("core/protocol.yaml", "\n    clear_and_reversible:     \"Run", "\n    renamed: \"Run", "C1: branch terminals with no `renders` entry: ['renamed']"),
        ("core/protocol.yaml", "[\"confirmation_format_shapes.disambiguation\"]", "[\"confirmation_format_shapes.nothing\"]", "C2: `workflow.renders.not_clear` names"),
        ("core/protocol.yaml", "[\"confirmation_format_shapes.disambiguation\"]", "[]", "C2: `workflow.renders.not_clear` is empty"),
        ("core/protocol.yaml", "[\"confirmation_format_shapes.disambiguation\"]", "{a: b}", "C2: `workflow.renders.not_clear` must be"),
        ("core/grammar.ebnf", "\nOperationReport ", "\nOperationReportExtra ", "C3: `report_format_shapes.operation` maps to production"),
        ("core/protocol.yaml", "\nreport_format_shapes:\n", "\nreport_format_shapes:\n  stray:\n    shape: x\n", "C4: `report_format_shapes.stray`"),
        ("VERSION", ".", ".9", "C5: `core/protocol.yaml` header says"),
        ("extensions/relational/protocol.yaml", "\n  version: \"", "\n  version: \"0", "C5: `extensions/relational/protocol.yaml` meta.version says"),
        ("extensions/relational/dictionary.yaml", "# Version:", "# Edition:", "C5: `extensions/relational/dictionary.yaml` has no version header"),
        ("core/protocol.yaml", "      Undo: {undo}\n", "", "C6: `report_format_shapes.operation` has no line `Undo:"),
        ("core/protocol.yaml", "      Undo: {undo}\n", "      Undo:\n", "C6: `report_format_shapes.operation` has no line `Undo:"),
        ("core/protocol.yaml", "[Assumed: {reading}, because", "[Assumed: something, because", "C6: `report_format_shapes.read_with_notes` has no line `[Assumed:"),
        ("core/protocol.yaml", "[Not operationalized", "[Left open", "C6: `confirmation_format_shapes.read` has no line"),
        ("core/protocol.yaml", "      Not reversible: {reason}\n", "", "C6: `confirmation_format_shapes.operation` has no line `Not reversible:"),
        ("core/protocol.yaml", "      Pre-confirmed by: \"{request_words}\"\n", "", "C6: `record_format_shapes.pre_confirmed` has no line `Pre-confirmed by:"),
        ("core/protocol.yaml", "\nundo:\n", "\nundone:\n", "C6: the rule `undo.rule` is missing or empty."),
        ("core/protocol.yaml", "\nundo:\n", "\nundo:\n  rule: \"\"\nwas:\n", "C6: the rule `undo.rule` is missing or empty."),
        ("core/grammar.ebnf", "Scope UndoLine ", "Scope ", "C6: the production for `report_format_shapes.operation` has no required UndoLine"),
        ("core/grammar.ebnf", "Scope UndoLine ", "Scope [UndoLine] ", "C6: the production for `report_format_shapes.operation` has no required UndoLine"),
        ("core/grammar.ebnf", "Scope UndoLine ", "Scope /* UndoLine */ ", "C6: the production for `report_format_shapes.operation` has no required UndoLine"),
        ("core/grammar.ebnf", "\nUndoLine ", "\nUndoRow ", "C6: the production for `report_format_shapes.operation` has no required UndoLine"),
        ("core/grammar.ebnf", "ArgumentList GateReasonLine", "ArgumentList [GateReasonLine]", "C6: the production for `confirmation_format_shapes.read` has no required GateReasonLine"),
        ("core/protocol.yaml", "    clear_and_reversible:     [\"report_format_shapes.operation\"", "    clear_and_reversible:     [\"confirmation_format_shapes.disambiguation\"", "C7: `workflow.renders.clear_and_reversible` is"),
        ("core/protocol.yaml", "[\"record_format_shapes.pre_confirmed\", ", "[", "C7: `workflow.renders.clear_not_reversible_pre_confirmed` is"),
        ("core/protocol.yaml", "    clear_and_reversible:     [\"report", "    clear_and_reversible:     [\"confirmation_format_shapes.operation\", \"report", "C7: `workflow.renders.clear_and_reversible` is"),
        ("core/protocol.yaml", "        name: \"asked-for work\"\n        rule: ", "        name: \"asked-for work\"\n        rule: \" \"\n        was: ", "C7: `workflow.standing_grant.conditions` SG2 has neither"),
        ("core/protocol.yaml", "    clear_not_reversible_standing_grant: \"Write", "    clear_not_reversible_standing_grant: \"\" # \"Write", "C7: `workflow.branch.clear_not_reversible_standing_grant` is empty."),
        ("core/protocol.yaml", "EN1, EN2, EN3, or EN4", "EN1, EN2, or EN3", "C7: `enforcement.audit` does not mention EN4."),
        ("core/protocol.yaml", "    standing_grant: \"A grant", "    granted: \"A grant", "C7: `workflow.properties.standing_grant` is missing or empty."),
        ("core/protocol.yaml", "      Act: {action} on {target}\n", "", "C6: `record_format_shapes.standing_grant` has no line `Act:"),
        ("core/grammar.ebnf", "PreConfirmedRecord | StandingGrantRecord", "PreConfirmedRecord", "C6: `Record` in core/grammar.ebnf has no alternative `StandingGrantRecord`"),
        ("core/grammar.ebnf", "'[Under standing grant:' GrantId ']'", "''", "C6: the production for `report_format_shapes.operation` has no GrantLine"),
        ("core/grammar.ebnf", "GrantId ',' Date 'Act:'", "GrantId 'Act:'", "C6: the production for `record_format_shapes.standing_grant` has no required Date"),
        ("core/protocol.yaml", "\nhost_declaration:\n", "\nhost_notes:\n", "C7: `host_declaration.rule` is missing or empty."),
        ("core/protocol.yaml", "name: \"nothing delivered\"\n        ask:", "name: \"nothing delivered\"\n        asks:", "C7: `workflow.reversible.tests` RV1 has neither"),
        ("extensions/relational/dictionary.yaml", "\n  version: \"", "\n  version: \"0", "C5: `extensions/relational/dictionary.yaml` meta.version says"),
        ("core/protocol.yaml", "\n  reversible:\n    definition", "\n  reverse:\n    definition", "C7: `workflow.reversible.tests` has []"),
        ("core/protocol.yaml", "- id: \"EN3\"", "- id: \"EN9\"", "C7: `enforcement.evidence` has"),
        ("core/protocol.yaml", "\nenforcement:\n", "\nadvice:\n", "C7: `enforcement.irreversible` is missing or empty."),
    ])
    func oneBreakIsReported(path: String, old: String, new: String, expected: String) throws {
        try mutated(path, old, new) { root in
            let failures = try ConformanceCheck(root: root).run().failures
            #expect(failures.contains { $0.hasPrefix(expected) }, "\(failures)")
        }
    }

    @Test func missingCarrierIsReported() throws {
        try mutated("VERSION", ".", ".") { root in
            try FileManager.default.removeItem(
                at: root.appendingPathComponent("extensions/relational/grammar.ebnf"))
            let failures = try ConformanceCheck(root: root).run().failures
            #expect(failures.count == 1 && failures[0].hasSuffix("does not exist."))
        }
    }

    @Test func unreadableRepositoryIsNotAPass() {
        #expect(throws: CheckError.self) {
            try ConformanceCheck(root: URL(fileURLWithPath: "/nonexistent"))
        }
    }
}

@Suite struct IndexCheckTests {
    @Test func repositoryPasses() throws {
        #expect(try IndexCheck(root: repository).run().failures == [])
    }

    @Test(arguments: [
        ("00_principles/INDEX.md", "| [P01](", "| P01 (", "I: `00_principles/pragmatics/P01_modal_pragmatics.md` has no INDEX.md row"),
        ("00_principles/INDEX.md", "| [P01](", "| [P09](", "I: INDEX row `P09`"),
        ("00_principles/INDEX.md", "| Modal Pragmatics |", "| Modality |", "I: `P01` title mismatch"),
        ("00_principles/INDEX.md", "| Modal Pragmatics | active |", "| Modal Pragmatics | deprecated |", "I: `P01` status mismatch"),
        ("00_principles/INDEX.md", "(pragmatics/P01_modal_pragmatics.md)", "(pragmatics/P02_multi_representation.md)", "I: INDEX row `P01` links"),
        ("00_principles/pragmatics/P01_modal_pragmatics.md", "id: \"P01\"", "id: \"P07\"", "I: `P01_modal_pragmatics.md` frontmatter id `P07`"),
        ("00_principles/pragmatics/P01_modal_pragmatics.md", "---\nid:", "id:", "I: `00_principles/pragmatics/P01_modal_pragmatics.md` has no YAML frontmatter."),
        ("00_principles/pragmatics/P01_modal_pragmatics.md", "- \"MP01\":", "- \"MP77\":", "II: `P01_modal_pragmatics.md` related_to `MP77`"),
    ])
    func oneBreakIsReported(path: String, old: String, new: String, expected: String) throws {
        try mutated(path, old, new) { root in
            let failures = try IndexCheck(root: root).run().failures
            #expect(failures.contains { $0.hasPrefix(expected) }, "\(failures)")
        }
    }
}
