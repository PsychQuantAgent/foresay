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

/// Problems with the shape of `node`: fields that are missing, unknown, repeated,
/// empty, or of the wrong kind. `path` is where the node is, for the messages.
///
/// YAML lets a key carry a tag, and the parser then takes `a` and `!x a` for two
/// keys. Both read as `a`, so a repeated text is an error, and `value` finds only
/// the key without a tag.
func structureProblems(_ node: Node?, fields: [ProfileField], path: String) -> [String] {
    guard let mapping = node?.mapping else { return ["`\(path)` is not a mapping of fields."] }
    let names = mapping.keys.map { $0.text ?? "?" }
    let unknown = names.filter { name in !fields.contains { $0.name == name } }.sorted().map {
        "`\(path)` has an unknown field `\($0)`."
    }
    let repeated = Dictionary(grouping: names, by: { $0 }).filter { $0.value.count > 1 }.keys.sorted().map {
        "`\(path)` has the field `\($0)` more than once."
    }
    return unknown + repeated + fields.flatMap { field -> [String] in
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
        return node?.strictBool == nil ? ["`\(path)` must be true or false."] : []
    case .positiveInteger:
        return node?.strictPositiveInteger == nil ? ["`\(path)` must be a whole number above 0."] : []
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

extension Node {
    /// Texts of the scalars and kinds of the collections whose tag says something
    /// else than the same content would without one. Everything here is read by its
    /// text, so such a tag would make the YAML and the printed JSON disagree.
    var meaningfulTags: [String] {
        switch self {
        case .scalar(let scalar):
            let untagged = scalar.style == .plain
                ? Node(scalar.string, .implicit, .plain).tag.description : "tag:yaml.org,2002:str"
            return tag.description == untagged ? [] : ["`\(tag.description)` on `\(scalar.string)`"]
        case .mapping(let mapping):
            let inner = mapping.flatMap { $0.key.meaningfulTags + $0.value.meaningfulTags }
            return (tag.description == "tag:yaml.org,2002:map" ? [] : ["`\(tag.description)` on a mapping"]) + inner
        case .sequence(let sequence):
            let inner = sequence.flatMap(\.meaningfulTags)
            return (tag.description == "tag:yaml.org,2002:seq" ? [] : ["`\(tag.description)` on a list"]) + inner
        case .alias:
            return ["an alias that stands for nothing"]
        }
    }

    /// `true` and `false`, and none of YAML's other spellings.
    var strictBool: Bool? {
        guard scalar?.style == .plain else { return nil }
        return text.flatMap(Bool.init)
    }

    /// Plain decimal digits: YAML also reads `010` as 8 and `24:00` as 1440.
    var strictPositiveInteger: Int? {
        guard let text, text.wholeMatch(of: /[1-9][0-9]*/) != nil else { return nil }
        return Int(text)
    }
}

private func isFilled(_ node: Node?) -> Bool {
    guard let node, !node.isNull, let text = node.text else { return false }
    return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
}
