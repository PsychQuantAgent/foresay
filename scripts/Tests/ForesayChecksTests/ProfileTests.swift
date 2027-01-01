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
        ("host: claude-code", "host: relational", "not an extension with `grantable_acts`"),
        ("host: claude-code", "host: ../core", "not an extension with `grantable_acts`"),
        ("  - deploy\n", "  - send_message\n", "`pre_confirmable_acts` names `send_message`"),
        ("act: create_issue", "act: send_message", "is not one of the extension's `grantable_acts`"),
        ("id: push-topic-branch", "id: merge-after-pipeline", "more than one grant with the id"),
        ("checked_by: program", "checked_by: probably", "not `program` or `judgment`"),
        ("        check: \"gh repo view {repo} --json viewerPermission\"\n", "", "names no `check`"),
        ("checked_by: program", "checked_by: judgment", "has a `check`, so it is checked by a program"),
        ("date: \"2027-01-02\"", "date: \"2027-02-30\"", "not a date like"),
        ("date: \"2027-01-02\"", "date: soon", "not a date like"),
        ("    reason: \"The requester starts", "    why: \"The requester starts", "unknown field `why`"),
        ("    reason: \"The requester starts", "    why: \"The requester starts", "standing_grants[4].reason` is missing"),
        ("    delivers: false", "    delivers: maybe", "must be true or false"),
        ("    delivers: false", "    delivers: false\n    unreviewed: \"x\"", "only for a grant that delivers"),
        ("    delivers: false", "    delivers: true", "needs exactly one of"),
        ("    delivers: false", "    delivers: true\n    unreviewed: \"x\"", "does not allow `upload_file` to deliver unreviewed"),
        ("act: upload_file", "act: deploy", "`deploy` always delivers"),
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
