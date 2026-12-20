/// Generated benchmark text: prose lines with some non-ASCII words, or one long line.
struct Fixture {
    private static let words = ["the", "quick", "typography", "leading", "kerning", "café", "naïve", "→", "👍🏽", "source", "line", "chunk"]

    let name: String
    let text: String

    init(name: String, bytes: Int, lineBreaks: Bool) {
        var generator = SplitMix64(seed: 42)
        var text = ""
        text.reserveCapacity(bytes + 64)
        var lineLength = 0
        while text.utf8.count < bytes {
            text += Self.words[Int(generator.next() % UInt64(Self.words.count))]
            lineLength += 1
            if lineBreaks == true, lineLength == 12 {
                text += "\n"
                lineLength = 0
            }
            else {
                text += " "
            }
        }
        self.name = name
        self.text = text
    }
}
