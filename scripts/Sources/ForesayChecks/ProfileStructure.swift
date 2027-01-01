import Foundation
import Yams

/// The fields of a host profile, as data: what each is called, whether it must be
/// there, and what it holds. The same tables are written for readers in
/// core/host-profile.md; a test compares the two.
struct ProfileField: Sendable {
    indirect enum Kind: Sendable {
        case text
        case texts
        case bool
        case positiveInteger
        case table([ProfileField])
        case tables([ProfileField])
    }

    let name: String
    let required: Bool
    let kind: Kind

    static func required(_ name: String, _ kind: Kind) -> ProfileField {
        ProfileField(name: name, required: true, kind: kind)
    }

    static func optional(_ name: String, _ kind: Kind) -> ProfileField {
        ProfileField(name: name, required: false, kind: kind)
    }

    static let condition = [
        required("text", .text), required("checked_by", .text), optional("check", .text),
    ]

    static let profile = [
        required("foresay", .text),
        required("host", .text),
        optional("prevails_over", .texts),
        optional("undo_window_hours", .positiveInteger),
        optional("ordinary_cost", .text),
        optional("incidental_text", .texts),
        optional("pre_confirmable_acts", .texts),
        optional("reversible_operations", .tables([
            required("operation", .text), required("undo", .text),
            optional("compensation", .bool), optional("conditions", .tables(condition)),
        ])),
        optional("standing_grants", .tables([
            required("id", .text), required("act", .text),
            required("conditions", .tables(condition)), required("delivers", .bool),
            optional("independent_check", .table([
                required("reviewers", .text), required("other_family", .text),
                required("verdict_read_by", .text), required("tests", .text),
            ])),
            optional("unreviewed", .text), required("reason", .text), required("date", .text),
        ])),
    ]
}

/// Problems with the shape of `node`: fields that are missing, unknown, empty, or
/// of the wrong kind. `path` is where the node is, for the messages.
func structureProblems(_ node: Node?, fields: [ProfileField], path: String) -> [String] {
    guard let mapping = node?.mapping else { return ["`\(path)` is not a mapping of fields."] }
    let names = mapping.keys.map { $0.text ?? "?" }
    let unknown = names.filter { name in !fields.contains { $0.name == name } }.sorted().map {
        "`\(path)` has an unknown field `\($0)`."
    }
    return unknown + fields.flatMap { field -> [String] in
        let place = "\(path).\(field.name)"
        guard names.contains(field.name) else {
            return field.required ? ["`\(place)` is missing."] : []
        }
        return kindProblems(node?.value(field.name), kind: field.kind, path: place)
    }
}

private func kindProblems(_ node: Node?, kind: ProfileField.Kind, path: String) -> [String] {
    switch kind {
    case .text:
        return isFilled(node) ? [] : ["`\(path)` must be a text that is not empty."]
    case .bool:
        return node?.bool == nil ? ["`\(path)` must be true or false."] : []
    case .positiveInteger:
        return (node?.int ?? 0) > 0 ? [] : ["`\(path)` must be a whole number above 0."]
    case .texts:
        let items = node?.sequence.map(Array.init) ?? []
        return !items.isEmpty && items.allSatisfy(isFilled)
            ? [] : ["`\(path)` must be a list of texts that is not empty."]
    case .table(let fields):
        return structureProblems(node, fields: fields, path: path)
    case .tables(let fields):
        guard let items = node?.sequence.map(Array.init), !items.isEmpty else {
            return ["`\(path)` must be a list that is not empty."]
        }
        return items.enumerated().flatMap { index, item in
            structureProblems(item, fields: fields, path: "\(path)[\(index + 1)]")
        }
    }
}

private func isFilled(_ node: Node?) -> Bool {
    guard let node, !node.isNull, let text = node.text else { return false }
    return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
}
