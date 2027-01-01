import Foundation

/// The part of a session's instructions that a host profile decides, as Markdown.
/// `../../loader/` puts the protocol digest before it.
///
/// It is written from a validated profile, never from the YAML, and says of each
/// grant everything that has to be tested. What the profile does not say is stated
/// with its default, so that silence is not read as permission.
public struct ProfileDocument {
    let profile: HostProfile

    public init(_ profile: HostProfile) {
        self.profile = profile
    }

    public var markdown: String {
        [heading, requests, limits, reversible, grants].joined(separator: "\n\n")
    }

    private var heading: String {
        let prevails = (profile.prevailsOver ?? []).map(line)
        return """
            ## Host profile

            What the user allowed in advance, for the host `\(profile.host)`. The lists are closed: a case that only resembles an entry is not covered.

            Where another instruction is stricter than this profile, the stricter one holds\(
                prevails.isEmpty ? "." : ", except for: " + prevails.joined(separator: "; ") + ".")
            """
    }

    private var requests: String {
        let acts = (profile.preConfirmableActs ?? []).map(code)
        let text = (profile.incidentalText ?? []).map(line)
        return """
            ### Acts that a request may confirm by itself

            \(acts.isEmpty ? "None. Confirm every irreversible act." : acts.joined(separator: ", "))

            Text you wrote that does not need its own confirmation then: \(text.isEmpty ? "none" : text.joined(separator: ", ")). Show it in the line that quotes the request.
            """
    }

    private var limits: String {
        """
        ### Cost and undo

        - Ordinary cost: \(profile.ordinaryCost.map(line) ?? "one lookup, one edit, or one command, unless unusually large"). Money is never ordinary.
        - An undo must last at least \(profile.undoWindowHours ?? 24) hours.
        """
    }

    private var reversible: String {
        let entries = (profile.reversibleOperations ?? []).map { operation in
            """
            - **\(line(operation.operation))**. Undo: \(line(operation.undo)).\(
                operation.compensation == true ? " This leaves the original in place, and the user accepts that as the undo." : "")
            \(conditions(operation.conditions ?? [], indent: "  "))
            """.trimmingTrailingNewlines
        }
        return """
            ### Operations with a known undo

            \(entries.isEmpty ? "None listed. Test each operation." : entries.joined(separator: "\n"))

            The list supplies the undo step. Check each time that nothing reaches anyone else, that the cost is ordinary, and that the undo will work.
            """
    }

    private var grants: String {
        guard let grants = profile.standingGrants else {
            return "### Standing grants\n\nNone."
        }
        return """
            ### Standing grants

            A grant lets one named act run without asking. Before each such act:

            1. Run `foresay-profile`. It reads the profile again and prints it as JSON. If it fails, or the grant is gone or different, go by what it prints, not by this file.
            2. The act must serve what the user asked for, and the user must not have said to ask, to wait, or to leave it out.
            3. Test every condition for this run. One that you cannot determine does not hold.
            4. If the act sets off another irreversible act, that one needs a grant too.
            5. Write one line: the grant, its date, the act, its target and scope, and how each condition was found to hold. For an act that reaches others, add who checked the content, or that the grant accepts it unchecked.
            6. Run it, and name the grant in the report.

            If any of this fails, show the act and wait for a yes.

            \(grants.map(grant).joined(separator: "\n\n"))
            """
    }

    private func grant(_ grant: HostProfile.StandingGrant) -> String {
        """
        #### \(grant.id)

        Act: \(code(grant.act)). Given \(grant.date). \(line(grant.reason))

        \(conditions(grant.conditions, indent: ""))

        \(delivery(grant))
        """
    }

    private func delivery(_ grant: HostProfile.StandingGrant) -> String {
        if let check = grant.independentCheck {
            return """
                Reaches others. Checked before that by: \(line(check.reviewers)). Human or of another model family: \(line(check.otherFamily)). Verdict read by: \(line(check.verdictReadBy)). Tests: \(line(check.tests)). Without that check for this content, the grant does not cover the act.
                """
        }
        return grant.unreviewed.map { "Reaches others, and the user accepts it unchecked: \(line($0))" }
            ?? "Reaches nobody else under these conditions."
    }

    private func conditions(_ conditions: [HostProfile.Condition], indent: String) -> String {
        conditions.map { condition in
            "\(indent)- \(line(condition.text)) "
                + (condition.check.map { "(check: \(line($0)))" } ?? "(your judgment; unsure means no)")
        }.joined(separator: "\n")
    }

    private func code(_ text: String) -> String { "`\(line(text))`" }

    /// A text of the profile on one line, so that it cannot start a heading or a
    /// list of its own.
    private func line(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .joined(separator: " ")
    }
}

extension String {
    fileprivate var trimmingTrailingNewlines: String {
        String(reversed().drop { $0.isNewline }.reversed())
    }
}
