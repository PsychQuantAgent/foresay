import Foundation
import ForesayChecks

let usage = """
    usage: foresay-check conformance|index [--root <repository>]
           foresay-check profile <file> [--root <repository>]

      conformance   core linkage and version coherence
      index         principle catalog, INDEX and frontmatter
      profile       a host profile; prints it as JSON when it is valid
      --root        the Foresay repository (default: the current directory)

    exit 0 = pass, 1 = fail, 2 = could not run
    """

func stop(_ message: String) -> Never {
    printError("✗ \(message)")
    exit(2)
}

func printError(_ message: String) {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
}

func root(from arguments: [String]) -> URL {
    switch arguments.count {
    case 0: return URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    case 2 where arguments[0] == "--root": return URL(fileURLWithPath: arguments[1])
    default: stop(usage)
    }
}

func report(_ result: CheckResult, title: String, scope: String) -> Int32 {
    guard !result.passed else {
        print(result.summary)
        return 0
    }
    print("✗ \(title): FAIL\n")
    result.failures.forEach { print("  - \($0)") }
    print("\n  \(result.failures.count) failure(s).\(scope)")
    return 1
}

/// Standard output carries the JSON of a valid profile and nothing else.
func report(_ outcome: ProfileCheck.Outcome) throws -> Int32 {
    switch outcome {
    case .valid(let profile):
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        print(String(decoding: try encoder.encode(profile), as: UTF8.self))
        return 0
    case .invalid(let problems):
        printError("✗ host profile: FAIL. It grants nothing.\n")
        problems.forEach { printError("  - \($0)") }
        return 1
    }
}

let arguments = Array(CommandLine.arguments.dropFirst())
guard let command = arguments.first else { stop(usage) }
let rest = Array(arguments.dropFirst())

do {
    switch command {
    case "conformance":
        exit(report(
            try ConformanceCheck(root: root(from: rest)).run(),
            title: "foresay conformance",
            scope: " Scope: core/ linkage (C0-C4, C6, C7) + version coherence across spec files (C5); "
                + "docs/ prose is not mechanised."))
    case "index":
        exit(report(try IndexCheck(root: root(from: rest)).run(), title: "foresay catalog index", scope: ""))
    case "profile":
        guard let file = rest.first, file != "--root" else { stop(usage) }
        let check = try ProfileCheck(
            root: root(from: Array(rest.dropFirst())), profile: URL(fileURLWithPath: file))
        exit(try report(check.run()))
    default:
        stop(usage)
    }
} catch {
    stop("\(error)")
}
