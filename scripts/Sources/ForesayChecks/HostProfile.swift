import Yams

/// A host profile that passed validation, as it is printed for other programs.
/// The format is described in core/host-profile.md.
public struct HostProfile: Codable, Equatable, Sendable {
    public struct Condition: Codable, Equatable, Sendable {
        public let text: String
        public let checkedBy: String
        public let check: String?

        enum CodingKeys: String, CodingKey {
            case text, check
            case checkedBy = "checked_by"
        }
    }

    public struct ReversibleOperation: Codable, Equatable, Sendable {
        public let operation: String
        public let undo: String
        public let compensation: Bool?
        public let conditions: [Condition]?
    }

    public struct IndependentCheck: Codable, Equatable, Sendable {
        public let reviewers: String
        public let otherFamily: String
        public let verdictReadBy: String
        public let tests: String

        enum CodingKeys: String, CodingKey {
            case reviewers, tests
            case otherFamily = "other_family"
            case verdictReadBy = "verdict_read_by"
        }
    }

    public struct StandingGrant: Codable, Equatable, Sendable {
        public let id: String
        public let act: String
        public let conditions: [Condition]
        public let delivers: Bool
        public let independentCheck: IndependentCheck?
        public let unreviewed: String?
        public let reason: String
        public let date: String

        enum CodingKeys: String, CodingKey {
            case id, act, conditions, delivers, unreviewed, reason, date
            case independentCheck = "independent_check"
        }
    }

    public let foresay: String
    public let host: String
    public let prevailsOver: [String]?
    public let undoWindowHours: Int?
    public let ordinaryCost: String?
    public let incidentalText: [String]?
    public let preConfirmableActs: [String]?
    public let reversibleOperations: [ReversibleOperation]?
    public let standingGrants: [StandingGrant]?
    /// Not a field of the file: what the extension says about each act that the
    /// profile names. The limits of an act are in its description.
    public internal(set) var acts: [String: String] = [:]

    enum CodingKeys: String, CodingKey {
        case foresay, host, acts
        case prevailsOver = "prevails_over"
        case undoWindowHours = "undo_window_hours"
        case ordinaryCost = "ordinary_cost"
        case incidentalText = "incidental_text"
        case preConfirmableActs = "pre_confirmable_acts"
        case reversibleOperations = "reversible_operations"
        case standingGrants = "standing_grants"
    }
}

// Read from the node that `structureProblems` accepted, not from the text again:
// a second reading of the YAML could find something else in it. The memberwise
// values are nil only for a field that the structure allows to be absent, so a nil
// here means that the two disagree, and the profile is refused.

extension HostProfile {
    init?(_ node: Node) {
        guard let foresay = node.value("foresay")?.text, let host = node.value("host")?.text,
            let operations = list(node.value("reversible_operations"), ReversibleOperation.init(node:)),
            let grants = list(node.value("standing_grants"), StandingGrant.init(node:))
        else { return nil }
        self.foresay = foresay
        self.host = host
        prevailsOver = texts(node.value("prevails_over"))
        undoWindowHours = node.value("undo_window_hours")?.strictPositiveInteger
        ordinaryCost = node.value("ordinary_cost")?.text
        incidentalText = texts(node.value("incidental_text"))
        preConfirmableActs = texts(node.value("pre_confirmable_acts"))
        reversibleOperations = node.value("reversible_operations").map { _ in operations }
        standingGrants = node.value("standing_grants").map { _ in grants }
    }
}

extension HostProfile.Condition {
    init?(node: Node) {
        guard let text = node.value("text")?.text, let checkedBy = node.value("checked_by")?.text
        else { return nil }
        self.init(text: text, checkedBy: checkedBy, check: node.value("check")?.text)
    }
}

extension HostProfile.ReversibleOperation {
    init?(node: Node) {
        guard let operation = node.value("operation")?.text, let undo = node.value("undo")?.text,
            let conditions = list(node.value("conditions"), HostProfile.Condition.init(node:))
        else { return nil }
        self.init(
            operation: operation, undo: undo, compensation: node.value("compensation")?.strictBool,
            conditions: node.value("conditions").map { _ in conditions })
    }
}

extension HostProfile.IndependentCheck {
    init?(node: Node) {
        guard let reviewers = node.value("reviewers")?.text,
            let otherFamily = node.value("other_family")?.text,
            let verdictReadBy = node.value("verdict_read_by")?.text, let tests = node.value("tests")?.text
        else { return nil }
        self.init(reviewers: reviewers, otherFamily: otherFamily, verdictReadBy: verdictReadBy, tests: tests)
    }
}

extension HostProfile.StandingGrant {
    init?(node: Node) {
        let check = node.value("independent_check")
        guard let id = node.value("id")?.text, let act = node.value("act")?.text,
            let conditions = list(node.value("conditions"), HostProfile.Condition.init(node:)),
            !conditions.isEmpty, let delivers = node.value("delivers")?.strictBool,
            let reason = node.value("reason")?.text, let date = node.value("date")?.text
        else { return nil }
        let independentCheck = check.flatMap(HostProfile.IndependentCheck.init(node:))
        guard (check == nil) == (independentCheck == nil) else { return nil }
        self.init(
            id: id, act: act, conditions: conditions, delivers: delivers,
            independentCheck: independentCheck, unreviewed: node.value("unreviewed")?.text,
            reason: reason, date: date)
    }
}

private func texts(_ node: Node?) -> [String]? {
    node?.sequence.map { $0.compactMap(\.text) }
}

/// Empty when there is no list; nil when an item of it cannot be read.
private func list<Item>(_ node: Node?, _ read: (Node) -> Item?) -> [Item]? {
    let items = node?.sequence.map(Array.init) ?? []
    let values = items.compactMap(read)
    return values.count == items.count ? values : nil
}
