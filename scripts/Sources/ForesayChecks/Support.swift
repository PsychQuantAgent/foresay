import Foundation
import Yams

/// What a check found. `summary` is printed when nothing failed.
public struct CheckResult: Sendable {
    public let failures: [String]
    public let summary: String

    public var passed: Bool { failures.isEmpty }
}

/// A problem with the environment (a file that cannot be read, YAML that does
/// not parse), as opposed to a spec that fails the check.
public struct CheckError: Error, CustomStringConvertible {
    public let description: String
}

func readText(_ url: URL) throws -> String {
    do {
        return try String(contentsOf: url, encoding: .utf8)
    } catch {
        throw CheckError(description: "cannot read \(url.path): \(error.localizedDescription)")
    }
}

func parseYAML(_ text: String, name: String) throws -> Node? {
    do {
        return try Yams.compose(yaml: text)
    } catch {
        throw CheckError(description: "\(name) is not valid YAML: \(error)")
    }
}

func exists(_ url: URL) -> Bool {
    FileManager.default.fileExists(atPath: url.path)
}

/// `['a', 'b']`
func quotedList(_ items: [String]) -> String {
    "[" + items.map { "'\($0)'" }.joined(separator: ", ") + "]"
}

extension Node {
    /// nil for a key that is absent and for a key whose value is empty.
    func value(_ key: String) -> Node? {
        guard let mapping, let node = mapping[key], !node.isNull else { return nil }
        return node
    }

    var isNull: Bool {
        guard let scalar, scalar.style == .plain || scalar.style == .any else { return false }
        return ["", "~", "null", "Null", "NULL"].contains(scalar.string)
    }

    var text: String? { scalar?.string }

    /// Keys of a mapping, sorted. Empty for anything else.
    var sortedKeys: [String] {
        (mapping?.keys.compactMap(\.text) ?? []).sorted()
    }

    /// Resolve a dotted path. nil when any part is absent.
    func resolve(_ dotted: String) -> Node? {
        dotted.split(separator: ".").reduce(Optional(self)) { node, part in
            node?.value(String(part))
        }
    }
}
