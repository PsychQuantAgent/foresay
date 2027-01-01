import Foundation
import Yams

/// Foresay principle-catalog index check.
///
/// Mechanises the two MUSTs the catalog README states in prose:
///
///   I. "Adding a principle requires updating INDEX.md in the same commit": an
///      entry not in INDEX.md is invisible. So every catalog file has exactly
///      one INDEX row, every row's target exists, and the row's ID, title, and
///      status agree with the file's frontmatter.
///  II. "`related_to` targets MUST be IDs that exist in this catalog": dangling
///      machine-followable links are forbidden (external lineage belongs in a
///      prose Provenance section instead).
///
/// A prose MUST with no checker is how the core carried a report obligation
/// with no report shape until issue #10; this is the same repair applied to the
/// catalog layer (issue #6).
///
/// HONEST BOUNDARY
///
/// This checks pairing and metadata agreement ONLY. It does not judge whether a
/// one-line description is accurate, whether an entry sits in the right tier,
/// or whether the principle's prose is true. Those stay human.
public struct IndexCheck {
    static let tiers = ["meta", "pragmatics", "rules", "derivations"]

    struct Row {
        let path: String
        let title: String
        let status: String
    }

    struct Entry {
        let url: URL
        let frontmatter: Node
    }

    let root: URL
    var catalog: URL { root.appendingPathComponent("00_principles") }

    public init(root: URL) {
        self.root = root
    }

    public func run() throws -> CheckResult {
        let rows = try indexRows()
        let (entries, entryFailures) = try catalogEntries()
        let failures = entryFailures
            + entries.sorted { $0.key < $1.key }.flatMap { checkRow(id: $0.key, $0.value, rows: rows) }
            + rows.sorted { $0.key < $1.key }.filter { entries[$0.key] == nil }.map {
                "I: INDEX row `\($0.key)` -> `\($0.value.path)` has no catalog file behind it."
            }
            + entries.sorted { $0.key < $1.key }.flatMap { checkLinks($0.value, known: entries) }
        return CheckResult(
            failures: failures,
            summary: """
                ✓ foresay catalog index: PASS (\(entries.count) entries, INDEX and frontmatter agree)
                  Scope: pairing + metadata agreement only. Content quality stays human.
                """
        )
    }

    /// Row shape: | [ID](path) | Title | status | one-line |
    private func indexRows() throws -> [String: Row] {
        let pattern = try Regex(
            #"\|\s*\[([A-Za-z]+[0-9]+)\]\(([^)]+)\)\s*\|\s*([^|]+?)\s*\|\s*([^|]+?)\s*\|"#)
        let text = try readText(catalog.appendingPathComponent("INDEX.md"))
        let pairs = text.split(whereSeparator: \.isNewline).compactMap { line -> (String, Row)? in
            guard let output = line.prefixMatch(of: pattern)?.output else { return nil }
            let groups = (1...4).compactMap { output[$0].substring.map(String.init) }
            guard groups.count == 4 else { return nil }
            return (groups[0], Row(path: groups[1], title: groups[2], status: groups[3]))
        }
        return Dictionary(pairs, uniquingKeysWith: { _, last in last })
    }

    private func catalogEntries() throws -> (entries: [String: Entry], failures: [String]) {
        let found = try Self.tiers.flatMap(markdownFiles).map { url in
            (url, try frontmatter(of: url))
        }
        let pairs = found.compactMap { url, node in
            node.map { (stemID(url), Entry(url: url, frontmatter: $0)) }
        }
        let failures = found.compactMap { url, node -> String? in
            guard let node else { return "I: `\(relative(url))` has no YAML frontmatter." }
            let id = node.value("id")?.text ?? "None"
            return id == stemID(url)
                ? nil
                : "I: `\(url.lastPathComponent)` frontmatter id `\(id)` != filename stem `\(stemID(url))`."
        }
        return (Dictionary(pairs, uniquingKeysWith: { _, last in last }), failures)
    }

    private func markdownFiles(in tier: String) throws -> [URL] {
        let directory = catalog.appendingPathComponent(tier)
        guard exists(directory) else { return [] }
        return try FileManager.default.contentsOfDirectory(atPath: directory.path)
            .filter { $0.hasSuffix(".md") }.sorted()
            .map { directory.appendingPathComponent($0) }
    }

    /// The YAML block between the first two `---` lines. nil if absent.
    private func frontmatter(of url: URL) throws -> Node? {
        let lines = try readText(url).split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) == "---" ? "---" : String($0) }
        guard lines.first == "---", let end = lines.dropFirst().firstIndex(of: "---") else { return nil }
        return try parseYAML(lines[1..<end].joined(separator: "\n"), name: relative(url))
    }

    /// Bidirectional pairing and metadata agreement.
    private func checkRow(id: String, _ entry: Entry, rows: [String: Row]) -> [String] {
        guard let row = rows[id] else {
            return [
                "I: `\(relative(entry.url))` has no INDEX.md row — an entry not in "
                    + "INDEX.md is invisible (catalog README, Contributor rules)."
            ]
        }
        let target = catalog.appendingPathComponent(row.path).standardizedFileURL.path
        let link = target == entry.url.standardizedFileURL.path
            ? nil : "I: INDEX row `\(id)` links `\(row.path)`, not `\(entry.url.lastPathComponent)`'s path."
        return [
            link,
            mismatch("title", id: id, row: row.title, entry),
            mismatch("status", id: id, row: row.status, entry),
        ].compactMap { $0 }
    }

    private func mismatch(_ key: String, id: String, row: String, _ entry: Entry) -> String? {
        let value = entry.frontmatter.value(key)?.text ?? "None"
        return row == value
            ? nil : "I: `\(id)` \(key) mismatch — INDEX `\(row)` vs frontmatter `\(value)`."
    }

    /// `related_to` is a list of single-key mappings: - "MP02": "title".
    private func checkLinks(_ entry: Entry, known: [String: Entry]) -> [String] {
        let items = entry.frontmatter.value("related_to")?.sequence.map(Array.init) ?? []
        let targets = items.flatMap { $0.mapping?.keys.compactMap(\.text) ?? [$0.text ?? "None"] }
        return targets.filter { known[$0] == nil }.map {
            "II: `\(entry.url.lastPathComponent)` related_to `\($0)` does not exist in the catalog — "
                + "record external lineage in a prose Provenance section instead."
        }
    }

    private func stemID(_ url: URL) -> String {
        String(url.lastPathComponent.split(separator: "_", maxSplits: 1).first ?? "")
    }

    private func relative(_ url: URL) -> String {
        "00_principles/\(url.deletingLastPathComponent().lastPathComponent)/\(url.lastPathComponent)"
    }
}
