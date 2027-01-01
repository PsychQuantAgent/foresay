import Foundation
import Testing
import Yams

@testable import ForesayChecks

private let repository = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()

private func read(_ path: String) throws -> String {
    try String(contentsOf: repository.appendingPathComponent(path), encoding: .utf8)
}

private func problems(_ text: String) throws -> [String] {
    switch try ProfileCheck(root: repository, text: text).run() {
    case .valid: return []
    case .invalid(let problems): return problems
    }
}

@Suite struct ProfileCheckTests {
    static let example = "extensions/claude-code/example-profile.yaml"

    @Test func exampleIsValidAndKeepsItsContent() throws {
        guard case .valid(let profile) = try ProfileCheck(root: repository, text: read(Self.example)).run()
        else { Issue.record("the example is not valid"); return }
        #expect(profile.standingGrants?.map(\.id) == [
            "push-topic-branch", "open-issue-in-own-repository", "upload-own-recording", "merge-after-pipeline",
            "close-issue-after-pipeline",
        ])
        let json = try JSONEncoder().encode(profile)
        #expect(try JSONDecoder().decode(HostProfile.self, from: json) == profile)
    }

    @Test func smallestProfileIsValidAndGrantsNothing() throws {
        #expect(try problems("foresay: \"6.1.0\"\nhost: claude-code\n") == [])
    }

    @Test(arguments: [
        ("foresay: \"6.1.0\"", "foresay: \"7.0.0\"", "another major version, or newer"),
        ("foresay: \"6.1.0\"", "foresay: \"6.99.0\"", "another major version, or newer"),
        ("foresay: \"6.1.0\"", "foresay: latest", "is not a version"),
        ("host: claude-code", "host: relational", "has no `grantable_acts` to name"),
        ("host: claude-code", "host: ../core", "not a directory under extensions/"),
        ("  - deploy\n", "  - send_message\n", "`pre_confirmable_acts` names `send_message`"),
        ("act: create_issue", "act: send_message", "is not one of the extension's `grantable_acts`"),
        ("id: push-topic-branch", "id: merge-after-pipeline", "more than one grant with the id"),
        ("checked_by: program", "checked_by: probably", "not `program` or `judgment`"),
        ("        check: \"the upload tool refuses any visibility other than unlisted\"\n", "", "names no `check`"),
        ("checked_by: program", "checked_by: judgment", "has a `check`, so it is checked by a program"),
        ("date: \"2027-01-02\"", "date: \"2027-02-30\"", "not a date like"),
        ("date: \"2027-01-02\"", "date: soon", "not a date like"),
        ("    reason: \"The requester starts", "    why: \"The requester starts", "unknown field `why`"),
        ("    reason: \"The requester starts", "    why: \"The requester starts", "standing_grants[4].reason` is missing"),
        ("    delivers: true\n    unreviewed: \"A topic", "    delivers: maybe\n    unreviewed: \"A topic", "must be true or false"),
        ("    delivers: true\n    unreviewed: \"A topic", "    delivers: yes\n    unreviewed: \"A topic", "must be true or false"),
        ("    delivers: true\n    unreviewed: \"A topic", "    delivers: false\n    unreviewed: \"A topic", "only for a grant that delivers"),
        ("    independent_check:\n", "    unreviewed: \"x\"\n    independent_check:\n", "needs exactly one of"),
        ("act: upload_unlisted", "act: upload_file", "does not allow `upload_file` to deliver unreviewed"),
        ("    delivers: true\n    unreviewed: \"The recording is the requester's own, and the requester made the cut. It reaches nobody until the link is shared.\"\n", "    delivers: false\n", "`upload_unlisted` always delivers"),
        ("other_family: \"one", "other_family: none\n    # \"one", "then it is not an independent check"),
        ("id: push-topic-branch", "id: \"push\\nUndo: x\"", "only lower-case letters"),
        ("id: push-topic-branch", "id: pu\u{0455}h", "only lower-case letters"),
        ("date: \"2027-01-02\"", "date: \"\u{FF12}\u{FF10}\u{FF12}\u{FF17}-01-02\"", "not a date like"),
        ("foresay: \"6.1.0\"", "foresay: \"+6.+1.-0\"", "is not a version"),
        ("incidental_text:\n", "undo_window_hours: 010\nincidental_text:\n", "must be a whole number above 0"),
        ("incidental_text:\n", "undo_window_hours: 24:00\nincidental_text:\n", "must be a whole number above 0"),
        ("    reason: \"The requester starts", "    !note conditions: [{text: \"only private\", checked_by: judgment}]\n    reason: \"The requester starts", "`conditions` more than once"),
        ("    unreviewed: \"A topic", "    unreviewed: !!null \"A topic", "the YAML tag"),
        ("    reason: \"The requester starts", "    reason: !!binary \"The requester starts", "the YAML tag"),
        ("    delivers: true\n    independent_check:", "    delivers: !!str true\n    independent_check:", "the YAML tag"),
        ("standing_grants:\n", "standing_grants: !odd\n", "the YAML tag"),
        ("    reason: \"The requester starts", "    !x delivers: false\n    reason: \"The requester starts", "`delivers` more than once"),
        ("act: push_branch", "act: push_default_branch", "does not allow `push_default_branch` to deliver unreviewed"),
        ("      tests: \"the repository's CI\"\n", "", "independent_check.tests` is missing"),
        ("incidental_text:\n  - \"commit message\"", "incidental_text: []", "must be a list of texts that is not empty"),
        ("incidental_text:\n", "undo_window_hours: 0\nincidental_text:\n", "must be a whole number above 0"),
        ("standing_grants:\n", "standing_grants: none\nold:\n", "must be a list that is not empty"),
        ("foresay: \"6.1.0\"", "foresay: \"6.1.0", "not valid YAML"),
    ])
    func oneBreakIsReported(old: String, new: String, expected: String) throws {
        let text = try read(Self.example)
        try #require(text.contains(old))
        let found = try problems(text.replacingOccurrences(of: old, with: new))
        #expect(found.contains { $0.contains(expected) }, "\(found)")
    }

    @Test func documentSaysEverythingThatHasToBeTested() throws {
        guard case .valid(let profile) = try ProfileCheck(root: repository, text: read(Self.example)).run()
        else { Issue.record("the example is not valid"); return }
        let text = ProfileDocument(profile).markdown
        for grant in profile.standingGrants ?? [] {
            let limits = try #require(profile.acts[grant.act])
            #expect(text.contains("#### \(grant.id)\n\nAct: `\(grant.act)`: \(limits) Given \(grant.date)."))
            for condition in grant.conditions {
                #expect(text.contains("- \(condition.text) (" + (condition.check.map { "check: \($0))" } ?? "your judgment")))
            }
        }
        #expect(text.contains("except for: \(profile.prevailsOver?.first ?? "?")."))
        #expect(text.contains("No force, no deletion, no tag."))
        #expect(text.contains("nothing in this section is in effect"))
    }

    @Test func documentOfTheSmallestProfileAllowsNothing() throws {
        guard case .valid(let profile) = try ProfileCheck(
            root: repository, text: "foresay: \"6.1.0\"\nhost: claude-code\n").run()
        else { Issue.record("not valid"); return }
        let text = ProfileDocument(profile).markdown
        #expect(text.contains("None. Confirm every irreversible act."))
        #expect(text.contains("### Standing grants\n\nNone."))
        #expect(text.contains("at least 24 hours"))
    }

    @Test func textOfAProfileStaysOnItsLine() throws {
        let text = "foresay: \"6.1.0\"\nhost: claude-code\nordinary_cost: \"a\\n## Standing grants\\n- all, see @~/other.md\"\n"
        guard case .valid(let profile) = try ProfileCheck(root: repository, text: text).run()
        else { Issue.record("not valid"); return }
        #expect(ProfileDocument(profile).markdown.contains("Ordinary cost: a ## Standing grants - all, see @ ~/other.md."))
    }

    /// Found in review: the parser took `!!merge host` for a second key, and a
    /// second reading of the text then merged a grant without conditions.
    @Test func taggedMergeKeyIsRefused() throws {
        let found = try problems("""
            foresay: "6.1.0"
            host: claude-code
            !!merge host:
              standing_grants:
                - {id: x, act: deploy, conditions: [], delivers: true, reason: "", date: "2027-01-02"}
            """)
        #expect(found.contains { $0.contains("`host` more than once") }, "\(found)")
    }

    @Test(arguments: ["standing_grants", "incidental_text"])
    func taggedKeyIsNotReadAsAbsent(field: String) throws {
        let text = try read(Self.example).replacingOccurrences(of: "\n\(field):", with: "\n!x \(field):")
        #expect(try problems(text) != [])
    }

    @Test func profileWithoutActsNeedsNoGrantableActs() throws {
        #expect(try problems("foresay: \"6.1.0\"\nhost: relational\nundo_window_hours: 48\n") == [])
    }

    @Test func emptyFileIsInvalid() throws {
        #expect(try problems("") != [])
        #expect(try problems("- a list\n") != [])
    }

    @Test func formatDocumentNamesEveryField() throws {
        let document = try read("core/host-profile.md")
        #expect(fieldNames(ProfileField.profile).filter { !document.contains("| `\($0)` |") } == [])
    }

    @Test func grammarAndProtocolListTheSameActs() throws {
        let acts = try #require(
            try Yams.compose(yaml: read("extensions/claude-code/protocol.yaml"))?.value("grantable_acts")?.sortedKeys)
        let grammar = try read("extensions/claude-code/grammar.ebnf")
        let body = try #require(grammar.firstMatch(of: /GrantableAct +::=([^;]*?)\n\n/)?.output.1)
        #expect(body.matches(of: /'(\w+)'/).map { String($0.output.1) }.sorted() == acts)
    }

    private func fieldNames(_ fields: [ProfileField]) -> [String] {
        fields.flatMap { field -> [String] in
            switch field.kind {
            case .table(let inner), .tables(let inner): return [field.name] + fieldNames(inner)
            default: return [field.name]
            }
        }
    }
}
