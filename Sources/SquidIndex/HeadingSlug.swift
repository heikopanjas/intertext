/// GitHub-style heading slugs, the anchors Markdown `#fragment` links match.
///
/// A slug is the heading's plain text, lowercased, keeping only letters, marks, numbers,
/// spaces, `-`, and `_`, with each space replaced by `-`. Everything else, including
/// punctuation and emoji, is dropped. Headings whose slug is already taken get `-1`, `-2`, and
/// so on, in document order, as on GitHub.
public enum HeadingSlug {
    /// The base slug for `text`, before duplicate suffixes.
    /// - Parameter text: A heading's plain text.
    /// - Returns: The slug; empty when no character survives.
    public static func slug(for text: String) -> String {
        var result = ""
        for scalar in text.lowercased().unicodeScalars where Self.isKept(scalar) == true {
            if scalar == " " {
                result.append("-")
            }
            else {
                result.unicodeScalars.append(scalar)
            }
        }
        return result
    }

    /// Unique slugs for `texts` in document order.
    /// - Parameter texts: Every heading's plain text, in document order.
    /// - Returns: One slug per heading, duplicates suffixed `-1`, `-2`, and so on.
    public static func uniqueSlugs(for texts: [String]) -> [String] {
        var used: Set<String> = []
        var suffixes: [String: Int] = [:]
        var slugs: [String] = []
        for text in texts {
            let base = Self.slug(for: text)
            var slug = base
            if used.contains(slug) == true {
                var suffix = suffixes[base, default: 0]
                repeat {
                    suffix += 1
                    slug = "\(base)-\(suffix)"
                } while used.contains(slug) == true
                suffixes[base] = suffix
            }
            used.insert(slug)
            slugs.append(slug)
        }
        return slugs
    }

    private static let keptCategories: Set<Unicode.GeneralCategory> = [
        .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
        .nonspacingMark, .spacingMark, .enclosingMark,
        .decimalNumber, .letterNumber, .otherNumber
    ]

    private static func isKept(_ scalar: Unicode.Scalar) -> Bool {
        if scalar == " " || scalar == "-" || scalar == "_" {
            return true
        }
        return Self.keptCategories.contains(scalar.properties.generalCategory)
    }
}
