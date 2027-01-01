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
        guard structure.isEmpty else { return .invalid(structure) }
        let profile: HostProfile
        do {
            profile = try YAMLDecoder().decode(HostProfile.self, from: text)
        } catch {
            return .invalid(["the profile cannot be read: \(error)"])
        }
        let problems = try rules(profile)
        return problems.isEmpty ? .valid(profile) : .invalid(problems)
    }

    private func rules(_ profile: HostProfile) throws -> [String] {
        guard let acts = try grantableActs(of: profile.host) else {
            return ["`host` is `\(profile.host)`, which is not an extension with `grantable_acts`."]
        }
        let grants = profile.standingGrants ?? []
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
        let parts = text.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        let numbers = parts.compactMap { $0 }
        return parts.count == 3 && numbers.count == 3 && numbers.allSatisfy { $0 >= 0 } ? numbers : nil
    }

    private func grantProblems(
        _ grant: HostProfile.StandingGrant, acts: [String: GrantableAct]
    ) -> [String] {
        let name = "grant `\(grant.id)`"
        let conditions = grant.conditions.flatMap { conditionProblems($0, in: name) }
        let date = isDate(grant.date) ? [] : ["\(name): `date` is `\(grant.date)`, not a date like 2027-01-31."]
        guard let act = acts[grant.act] else {
            return conditions + date + ["\(name): `\(grant.act)` is not one of the extension's `grantable_acts`."]
        }
        return conditions + date + deliveryProblems(grant, act: act, name: name)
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
        guard text.wholeMatch(of: /\d{4}-\d{2}-\d{2}/) != nil else { return false }
        let parts = text.split(separator: "-").compactMap { Int($0) }
        let components = DateComponents(
            calendar: Calendar(identifier: .gregorian), year: parts[0], month: parts[1], day: parts[2])
        return components.isValidDate
    }

    /// nil when the host is no extension, or its extension offers no grants.
    private func grantableActs(of host: String) throws -> [String: GrantableAct]? {
        guard host.wholeMatch(of: /[a-z0-9][a-z0-9-]*/) != nil else { return nil }
        let url = root.appendingPathComponent("extensions/\(host)/protocol.yaml")
        guard exists(url), let acts = try parseYAML(readText(url), name: url.path)?.value("grantable_acts")
        else { return nil }
        let pairs = try acts.sortedKeys.map { name -> (String, GrantableAct) in
            let delivers = acts.value(name)?.value("delivers")?.text
            guard let delivers, ["always", "depends"].contains(delivers),
                let unreviewed = acts.value(name)?.value("unreviewed")?.bool
            else {
                throw CheckError(description: "extensions/\(host): `\(name)` has no valid `delivers` and `unreviewed`")
            }
            return (name, GrantableAct(alwaysDelivers: delivers == "always", mayBeUnreviewed: unreviewed))
        }
        return Dictionary(uniqueKeysWithValues: pairs)
    }
}
