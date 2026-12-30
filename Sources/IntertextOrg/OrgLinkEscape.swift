/// How org writes brackets in a link's target: with a backslash before them, and every
/// backslash that would be read as such an escape doubled, as `org-link-escape` does.
public enum OrgLinkEscape {

    /// `target` as it is written between `[[` and `]`.
    public static func escaped(_ target: String) -> String {
        return Self.replacingBackslashes(in: target) { count, bracket in
            return String(repeating: "\\", count: count * 2 + (bracket == nil ? 0 : 1))
        }
    }

    /// What a target written in the source means.
    public static func unescaped(_ target: String) -> String {
        return Self.replacingBackslashes(in: target) { count, _ in
            return String(repeating: "\\", count: count / 2)
        }
    }

    /// Replaces the backslashes, if any, before each bracket and at the end; others are text.
    private static func replacingBackslashes(in target: String, with replacement: (Int, Character?) -> String) -> String {
        var result = ""
        var count = 0
        for character in target {
            if character == "\\" {
                count += 1
                continue
            }
            if character == "[" || character == "]" {
                result += replacement(count, character)
            }
            else {
                result += String(repeating: "\\", count: count)
            }
            result.append(character)
            count = 0
        }
        return result + replacement(count, nil)
    }
}
