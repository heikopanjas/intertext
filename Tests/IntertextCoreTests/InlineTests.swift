import Foundation
import Testing

@testable import IntertextCore

struct InlineTests {

    @Test
    func linkDefaultsToNoDestinationNoTitle() {
        let link = Link(rawDestination: "target", label: [.text("label")])
        #expect(link.destination == nil)
        #expect(link.title == nil)
        #expect(link.span == nil)
    }

    @Test
    func linkRetainsExplicitDestinationAndTitle() throws {
        let url = try #require(URL(string: "https://example.com"))
        let link = Link(destination: url, rawDestination: "https://example.com", label: [.text("x")], title: "a title")
        #expect(link.destination == url)
        #expect(link.title == "a title")
    }

    @Test
    func linkEquatableComparesAllFields() {
        let a = Link(rawDestination: "t", label: [.text("x")], title: "a")
        let b = Link(rawDestination: "t", label: [.text("x")], title: "a")
        let c = Link(rawDestination: "t", label: [.text("x")], title: "b")
        #expect(a == b)
        #expect(a != c)
    }

    @Test
    func imageRawInlineAndInlineEnumRoundTrip() {
        let image = Image(rawSource: "src", altText: [.text("alt")])
        #expect(image.source == nil)
        #expect(image.rawSource == "src")

        let raw = RawInline(format: .markdown, text: "raw")
        #expect(raw.format == .markdown)

        let span = SourceSpan(start: .start, end: .start)
        #expect(Inline.text("a") == Inline.text("a"))
        #expect(Inline.text("a") != Inline.text("b"))
        #expect(Inline.emphasis([.text("a")]) == Inline.emphasis([.text("a")]))
        #expect(Inline.strong([.text("a")]) == Inline.strong([.text("a")]))
        #expect(Inline.underline([.text("a")]) == Inline.underline([.text("a")]))
        #expect(Inline.strikethrough([.text("a")]) == Inline.strikethrough([.text("a")]))
        #expect(Inline.code("c") == Inline.code("c"))
        #expect(Inline.link(Link(rawDestination: "t", label: [])) == Inline.link(Link(rawDestination: "t", label: [])))
        #expect(Inline.image(image) == Inline.image(image))
        #expect(Inline.lineBreak(span) == Inline.lineBreak(span))
        #expect(Inline.lineBreak(nil) != Inline.lineBreak(span))
        #expect(Inline.raw(raw) == Inline.raw(raw))
        #expect(Inline.text("a") != Inline.code("a"))
    }
}
