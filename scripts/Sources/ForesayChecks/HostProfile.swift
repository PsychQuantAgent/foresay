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

    enum CodingKeys: String, CodingKey {
        case foresay, host
        case prevailsOver = "prevails_over"
        case undoWindowHours = "undo_window_hours"
        case ordinaryCost = "ordinary_cost"
        case incidentalText = "incidental_text"
        case preConfirmableActs = "pre_confirmable_acts"
        case reversibleOperations = "reversible_operations"
        case standingGrants = "standing_grants"
    }
}
