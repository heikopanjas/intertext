import IntertextText

extension TextReplacement {
    /// The one replacement that turns `old` into `new`: everything between their common prefix
    /// and common suffix, both kept on Unicode scalar boundaries. Text outside it is unchanged,
    /// so selections there keep their place.
    public static func difference(from old: String, to new: String) -> TextReplacement {
        let oldBytes = Array(old.utf8)
        let newBytes = Array(new.utf8)
        let limit = min(oldBytes.count, newBytes.count)
        var prefix = 0
        while prefix < limit, oldBytes[prefix] == newBytes[prefix] {
            prefix += 1
        }
        while prefix > 0, Self.isContinuation(oldBytes, at: prefix) == true || Self.isContinuation(newBytes, at: prefix) == true {
            prefix -= 1
        }
        var suffix = 0
        while suffix < limit - prefix, oldBytes[oldBytes.count - 1 - suffix] == newBytes[newBytes.count - 1 - suffix] {
            suffix += 1
        }
        while suffix > 0, Self.isContinuation(oldBytes, at: oldBytes.count - suffix) == true {
            suffix -= 1
        }
        let text = String(decoding: newBytes[prefix ..< newBytes.count - suffix], as: UTF8.self)
        return TextReplacement(range: prefix ..< oldBytes.count - suffix, text: text)
    }

    /// Whether `bytes[index]` continues a multi-byte scalar; `false` past the end.
    private static func isContinuation(_ bytes: [UInt8], at index: Int) -> Bool {
        return index < bytes.count && bytes[index] & 0xC0 == 0x80
    }
}
