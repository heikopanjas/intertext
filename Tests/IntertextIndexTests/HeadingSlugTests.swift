import Testing

@testable import IntertextIndex

struct HeadingSlugTests {

    @Test(arguments: [
        ("Typography", "typography"),
        ("Two Words", "two-words"),
        ("What's new?", "whats-new"),
        ("C++ & Swift!", "c--swift"),
        ("snake_case-and-dash", "snake_case-and-dash"),
        ("Café Ünïcode", "café-ünïcode"),
        ("Rocket 🚀 launch", "rocket--launch"),
        ("  padded  ", "--padded--"),
        ("Version 2.0", "version-20"),
        ("日本語", "日本語"),
        ("!!!", "")
    ])
    func slugs(text: String, expected: String) {
        #expect(HeadingSlug.slug(for: text) == expected)
    }

    @Test
    func duplicatesGetNumericSuffixesInOrder() {
        #expect(HeadingSlug.uniqueSlugs(for: ["Notes", "Notes", "Other", "Notes"]) == ["notes", "notes-1", "other", "notes-2"])
    }

    @Test
    func suffixesSkipSlugsThatAreAlreadyTaken() {
        #expect(HeadingSlug.uniqueSlugs(for: ["Notes 1", "Notes", "Notes"]) == ["notes-1", "notes", "notes-2"])
    }
}
