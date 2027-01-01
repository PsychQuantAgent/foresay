import Foundation
import ForesayChecks

let usage = """
    usage: foresay-check conformance|index [--root <repository>]

      conformance   core linkage and version coherence
      index         principle catalog, INDEX and frontmatter
      --root        the Foresay repository (default: the current directory)

    exit 0 = pass, 1 = fail, 2 = could not run
    """

func stop(_ message: String) -> Never {
    FileHandle.standardError.write(Data("✗ \(message)\n".utf8))
    exit(2)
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

let arguments = Array(CommandLine.arguments.dropFirst())
guard let command = arguments.first else { stop(usage) }
let repository = root(from: Array(arguments.dropFirst()))

do {
    switch command {
    case "conformance":
        exit(report(
            try ConformanceCheck(root: repository).run(),
            title: "foresay conformance",
            scope: " Scope: core/ linkage (C0-C4, C6, C7) + version coherence across spec files (C5); "
                + "docs/ prose is not mechanised."))
    case "index":
        exit(report(try IndexCheck(root: repository).run(), title: "foresay catalog index", scope: ""))
    default:
        stop(usage)
    }
} catch {
    stop("\(error)")
}
