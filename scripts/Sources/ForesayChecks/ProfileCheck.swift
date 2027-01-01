import Foundation
import Yams

/// Validates a host profile (core/host-profile.md).
///
/// It shows that a profile is complete, uses acts its extension allows, and says
/// for every grant that delivers something who checks the content or why nobody
/// does. It does not show that a condition is strict enough, that a named check
/// does what its text says, or that the requester approved the grant.
///
/// A profile with any problem grants nothing, so `run` returns either a profile or
/// the problems, never both.
public struct ProfileCheck {
    public enum Outcome: Sendable {
        case valid(HostProfile)
        case invalid([String])
    }

    struct GrantableAct {
        let description: String
        let alwaysDelivers: Bool
        let mayBeUnreviewed: Bool
    }

    let root: URL
    let text: String

    public init(root: URL, profile: URL) throws {
        self.init(root: root, text: try readText(profile))
    }

    init(root: URL, text: String) {
        self.root = root
        self.text = text
    }

    public func run() throws -> Outcome {
        let node: Node?
        do {
            node = try parseYAML(text, name: "the profile")
        } catch let error as CheckError {
            return .invalid([error.description])
        }
        let structure = structureProblems(node, fields: ProfileField.profile, path: "profile")
            + (node?.meaningfulTags ?? []).map { "the YAML tag \($0) changes what it means." }
        guard structure.isEmpty else { return .invalid(structure) }
        guard let profile = node.flatMap(HostProfile.init) else {
            return .invalid(["the profile cannot be read in one way only."])
        }
        let problems = try rules(profile)
        guard problems.isEmpty else { return .invalid(problems) }
        return .valid(try withActs(profile))
    }

    private func withActs(_ profile: HostProfile) throws -> HostProfile {
        let named = Set((profile.preConfirmableActs ?? []) + (profile.standingGrants ?? []).map(\.act))
        var result = profile
        result.acts = try (grantableActs(of: profile.host) ?? [:])
            .filter { named.contains($0.key) }.mapValues(\.description)
        return result
    }

    private func rules(_ profile: HostProfile) throws -> [String] {
        let grants = profile.standingGrants ?? []
        guard isExtension(profile.host) else {
            return ["`host` is `\(profile.host)`, which is not a directory under extensions/."]
        }
        let acts = try grantableActs(of: profile.host)
        guard let acts = acts ?? (grants.isEmpty && profile.preConfirmableActs == nil ? [:] : nil) else {
            return ["`host` is `\(profile.host)`, whose extension has no `grantable_acts` to name."]
        }
        let ids = Dictionary(grouping: grants, by: \.id).filter { $0.value.count > 1 }.keys.sorted()
        return try versionProblems(profile.foresay)
            + (profile.preConfirmableActs ?? []).filter { acts[$0] == nil }.map {
                "`pre_confirmable_acts` names `\($0)`, which is not one of the extension's acts."
            }
            + ids.map { "`standing_grants` has more than one grant with the id `\($0)`." }
            + grants.flatMap { grantProblems($0, acts: acts) }
            + (profile.reversibleOperations ?? []).flatMap { operation in
                (operation.conditions ?? []).flatMap { conditionProblems($0, in: operation.operation) }
            }
    }

    /// The same major version as the repository, and not newer than it.
    private func versionProblems(_ written: String) throws -> [String] {
        let current = try readText(root.appendingPathComponent("VERSION"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let profile = versionNumbers(written), let repository = versionNumbers(current) else {
            return ["`foresay` is `\(written)`, which is not a version like `\(current)`."]
        }
        guard profile[0] == repository[0], !repository.lexicographicallyPrecedes(profile) else {
            return ["`foresay` is \(written), and this repository is \(current): another major version, or newer."]
        }
        return []
    }

    private func versionNumbers(_ text: String) -> [Int]? {
        guard text.wholeMatch(of: /[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}/) != nil else { return nil }
        return text.split(separator: ".").compactMap { Int($0) }
    }

    private func grantProblems(
        _ grant: HostProfile.StandingGrant, acts: [String: GrantableAct]
    ) -> [String] {
        let name = "grant `\(grant.id)`"
        let conditions = grant.conditions.flatMap { conditionProblems($0, in: name) }
        let date = isDate(grant.date) ? [] : ["\(name): `date` is `\(grant.date)`, not a date like 2027-01-31."]
        let id = grant.id.wholeMatch(of: /[a-z0-9][a-z0-9-]*/) != nil
            ? [] : ["\(name): `id` may hold only lower-case letters, digits, and hyphens."]
        let fields = conditions + date + id + checkProblems(grant.independentCheck, name: name)
        guard let act = acts[grant.act] else {
            return fields + ["\(name): `\(grant.act)` is not one of the extension's `grantable_acts`."]
        }
        return fields + deliveryProblems(grant, act: act, name: name)
    }

    /// Only `tests` may say `none`: a check that nobody makes is no check.
    private func checkProblems(_ check: HostProfile.IndependentCheck?, name: String) -> [String] {
        guard let check else { return [] }
        return [
            ("reviewers", check.reviewers), ("other_family", check.otherFamily),
            ("verdict_read_by", check.verdictReadBy),
        ].filter { $0.1.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "none" }
            .map { "\(name): `independent_check.\($0.0)` is `none`; then it is not an independent check." }
    }

    /// SG5: what delivers is checked by someone else, or says why not.
    private func deliveryProblems(
        _ grant: HostProfile.StandingGrant, act: GrantableAct, name: String
    ) -> [String] {
        let checked = grant.independentCheck != nil
        let unreviewed = grant.unreviewed != nil
        guard grant.delivers else {
            return [
                act.alwaysDelivers ? "\(name): `\(grant.act)` always delivers, so `delivers` must be true." : nil,
                checked || unreviewed
                    ? "\(name): `independent_check` and `unreviewed` are only for a grant that delivers." : nil,
            ].compactMap { $0 }
        }
        guard checked != unreviewed else {
            return ["\(name): it delivers, so it needs exactly one of `independent_check` and `unreviewed`."]
        }
        return unreviewed && !act.mayBeUnreviewed
            ? ["\(name): the extension does not allow `\(grant.act)` to deliver unreviewed."] : []
    }

    private func conditionProblems(_ condition: HostProfile.Condition, in name: String) -> [String] {
        switch condition.checkedBy {
        case "program":
            return condition.check == nil
                ? ["\(name): the condition \"\(condition.text)\" is checked by a program but names no `check`."] : []
        case "judgment":
            return condition.check == nil
                ? [] : ["\(name): the condition \"\(condition.text)\" has a `check`, so it is checked by a program."]
        default:
            return ["\(name): `checked_by` is `\(condition.checkedBy)`, not `program` or `judgment`."]
        }
    }

    /// A day that exists, written YYYY-MM-DD.
    private func isDate(_ text: String) -> Bool {
        guard text.wholeMatch(of: /[0-9]{4}-[0-9]{2}-[0-9]{2}/) != nil else { return false }
        let parts = text.split(separator: "-").compactMap { Int($0) }
        let components = DateComponents(
            calendar: Calendar(identifier: .gregorian), year: parts[0], month: parts[1], day: parts[2])
        return components.isValidDate
    }

    private func isExtension(_ host: String) -> Bool {
        host.wholeMatch(of: /[a-z0-9][a-z0-9-]*/) != nil
            && exists(root.appendingPathComponent("extensions/\(host)/protocol.yaml"))
    }

    /// nil when the extension offers no grants.
    private func grantableActs(of host: String) throws -> [String: GrantableAct]? {
        let url = root.appendingPathComponent("extensions/\(host)/protocol.yaml")
        guard let acts = try parseYAML(readText(url), name: url.path)?.value("grantable_acts")
        else { return nil }
        let pairs = try acts.sortedKeys.map { name -> (String, GrantableAct) in
            let delivers = acts.value(name)?.value("delivers")?.text
            guard let delivers, ["always", "depends"].contains(delivers),
                let unreviewed = acts.value(name)?.value("unreviewed")?.strictBool,
                let description = acts.value(name)?.value("description")?.text, !description.isEmpty
            else {
                throw CheckError(description: "extensions/\(host): `\(name)` has no valid `description`, `delivers`, and `unreviewed`")
            }
            return (name, GrantableAct(
                description: description, alwaysDelivers: delivers == "always", mayBeUnreviewed: unreviewed))
        }
        return Dictionary(uniqueKeysWithValues: pairs)
    }
}
