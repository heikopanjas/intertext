import Foundation
import SquidCore
import SquidPresentation
import SquidStyle
import SquidText

// Times SquidText storage operations on generated fixtures. Build in release:
//
//     swift run -c release SquidTextBenchmark
//
// Each cell is the median and 95th percentile latency in microseconds of one operation.

let fixtures = [
    Fixture(name: "100 KiB", bytes: 100 * 1024, lineBreaks: true),
    Fixture(name: "1 MiB", bytes: 1024 * 1024, lineBreaks: true),
    Fixture(name: "10 MiB", bytes: 10 * 1024 * 1024, lineBreaks: true),
    Fixture(name: "1 MiB, one line", bytes: 1024 * 1024, lineBreaks: false)
]
let repetitions = 2000

print("| fixture | load (ms) | insert | delete | line lookup | offset to UTF-16 | UTF-16 to offset | caret step |")
print("|---|---|---|---|---|---|---|---|")
for fixture in fixtures {
    let start = ContinuousClock.now
    let original = TextSnapshot(fixture.text)
    let load = (ContinuousClock.now - start).components
    let loadMilliseconds = Double(load.seconds) * 1e3 + Double(load.attoseconds) / 1e15

    // Typing and deleting at one cursor in the middle; every edit keeps the previous snapshot alive.
    var snapshot = original
    var history: [TextSnapshot] = []
    var cursor = original.utf8Count / 2
    while original.text(in: cursor ..< cursor) == nil {
        cursor -= 1
    }
    let insert = Timing(count: repetitions) { index in
        if let next = snapshot.replacing((cursor + index) ..< (cursor + index), with: "x") {
            history.append(snapshot)
            snapshot = next
        }
    }
    let delete = Timing(count: repetitions) { index in
        let end = cursor + repetitions - index
        if let next = snapshot.replacing((end - 1) ..< end, with: "") {
            history.append(snapshot)
            snapshot = next
        }
    }

    var generator = SplitMix64(seed: 7)
    let lines = (0 ..< repetitions).map { _ in return Int(generator.next() % UInt64(original.lineCount)) }
    let offsets = (0 ..< repetitions).compactMap { _ in return original.line(at: Int(generator.next() % UInt64(original.lineCount)))?.range.upperBound }
    let positions = offsets.compactMap { original.position(at: $0) }
    let carets = (0 ..< repetitions).map { _ in
        var offset = Int(generator.next() % UInt64(original.utf8Count))
        while original.text(in: offset ..< offset) == nil {
            offset -= 1
        }
        return offset
    }
    var sink = 0
    let lineLookup = Timing(count: repetitions) { index in
        sink &+= original.line(at: lines[index])?.range.lowerBound ?? 0
    }
    let toPosition = Timing(count: positions.count) { index in
        sink &+= original.position(at: offsets[index])?.character ?? 0
    }
    let toOffset = Timing(count: positions.count) { index in
        sink &+= original.offset(of: positions[index]) ?? 0
    }
    let caretStep = Timing(count: repetitions) { index in
        sink &+= original.characterBoundary(after: carets[index]) ?? 0
        sink &+= original.characterBoundary(before: carets[index]) ?? 0
    }

    print(
        "| \(fixture.name) | \(String(format: "%.1f", loadMilliseconds)) | \(insert.description) | \(delete.description) | \(lineLookup.description) | \(toPosition.description) | \(toOffset.description) | \(caretStep.description) |"
    )
    precondition(snapshot.string == fixture.text && sink != 0 && history.count == 2 * repetitions, "benchmark edits went wrong")
}

// Full analysis (parse, normalize, style, flatten) of structured Markdown, in milliseconds.
let section = """
    ## Section heading

    A paragraph with *emphasis*, **strong text**, `code`, and a [link](other.md#anchor) that
    runs over two lines.

    - first item
    - second item with **bold**
      1. nested

    ```swift
    let value = 42
    ```


    """
let analyzer = DocumentAnalyzer(theme: Theme(rules: [StyleRule(selector: .strong, textStyle: TextStyleOverrides(fontWeight: .bold))]))
print("")
print("| markdown | analysis (ms) |")
print("|---|---|")
for size in [100 * 1024, 1024 * 1024] {
    let text = String(repeating: section, count: size / section.utf8.count + 1)
    let document = SourceDocument(
        identity: SourceIdentity(uri: URL(fileURLWithPath: "/bench.md"), format: .markdown, language: nil), text: TextSnapshot(text))
    var blocks = 0
    let analysis = Timing(count: 10) { _ in
        blocks &+= analyzer.analyze(document).blocks.count
    }
    print("| \(size / 1024) KiB | \(String(format: "%.1f / %.1f", analysis.median / 1000, analysis.p95 / 1000)) |")
    precondition(blocks > 0, "analysis produced nothing")
}
