import IntertextCode
import IntertextCore
import Testing

/// Reading and inserting the `intertext-id:` marker at the top of a code file.
struct CodeHeaderTests {

    private static let slashes = CommentSyntax(prefix: "//")
    private static let hash = CommentSyntax(prefix: "#")
    private static let block = CommentSyntax(prefix: "/*", suffix: "*/")

    @Test(arguments: [
        ("// intertext-id: abc\nlet a = 1\n", Self.slashes, "abc"),
        ("  //intertext-id:abc  \r\n", Self.slashes, "abc"),
        ("\t//\tintertext-id:\tabc", Self.slashes, "abc"),
        ("#!/usr/bin/env python3\n# intertext-id: p1\n", Self.hash, "p1"),
        ("# -*- coding: utf-8 -*-\n# intertext-id: p2\n", Self.hash, "p2"),
        ("#!/usr/bin/ruby\n# encoding: utf-8\n# intertext-id: r1\n", Self.hash, "r1"),
        ("#!/bin/sh\n# vim: set fileencoding=utf-8 :\n# intertext-id: s1\n", Self.hash, "s1"),
        ("@charset \"UTF-8\";\n/* intertext-id: c1 */\n", Self.block, "c1"),
        ("<?xml version=\"1.0\"?>\n<!-- intertext-id: x1 -->\n", CommentSyntax(prefix: "<!--", suffix: "-->"), "x1"),
        ("/* intertext-id: c2*/", Self.block, "c2"),
        ("// intertext-id:\n", Self.slashes, ""),
        ("// intertext-id: two words\n", Self.slashes, "two words")
    ])
    func markersAreRead(source: String, comment: CommentSyntax, value: String) {
        #expect(CodeHeader(source: source, comment: comment).marker?.value == value)
    }

    @Test(arguments: [
        ("", Self.slashes),
        ("let a = 1\n// intertext-id: late\n", Self.slashes),
        ("# intertext-id: wrong comment\n", Self.slashes),
        ("// intertext-ids: abc\n", Self.slashes),
        ("// coding: utf-8\n// intertext-id: ok-only-after-comment\n", Self.hash),
        ("/* intertext-id: open\n", Self.block),
        ("#!/bin/sh\n# coding: utf-8\nset -e\n# intertext-id: too-late\n", Self.hash)
    ])
    func otherLinesAreNotMarkers(source: String, comment: CommentSyntax) {
        #expect(CodeHeader(source: source, comment: comment).marker == nil)
    }

    @Test
    func markerSpansLocateTheValue() throws {
        let marker = try #require(CodeHeader(source: "#!/bin/sh\n# intertext-id: é1 \n", comment: Self.hash).marker)
        #expect(marker.valueSpan == SourceSpan(start: SourceLocation(utf8Offset: 26, line: 2, column: 17), end: SourceLocation(utf8Offset: 29, line: 2, column: 19)))
        #expect(marker.span == SourceSpan(start: SourceLocation(utf8Offset: 10, line: 2, column: 1), end: SourceLocation(utf8Offset: 30, line: 2, column: 20)))
    }

    @Test(arguments: [
        ("", Self.slashes, "// intertext-id: n1\n"),
        ("let a = 1", Self.slashes, "// intertext-id: n1\nlet a = 1"),
        ("let a = 1\r\nlet b = 2\r\n", Self.slashes, "// intertext-id: n1\r\nlet a = 1\r\nlet b = 2\r\n"),
        ("#!/bin/sh\r\necho\n", Self.hash, "#!/bin/sh\r\n# intertext-id: n1\r\necho\n"),
        ("#!/bin/sh", Self.hash, "#!/bin/sh\n# intertext-id: n1"),
        ("#!/usr/bin/env python3\n# -*- coding: utf-8 -*-\nprint(1)\n", Self.hash, "#!/usr/bin/env python3\n# -*- coding: utf-8 -*-\n# intertext-id: n1\nprint(1)\n"),
        ("@charset \"UTF-8\";\nbody {}\n", Self.block, "@charset \"UTF-8\";\n/* intertext-id: n1 */\nbody {}\n")
    ])
    func insertionsGoAfterTheShebangAndEncodingLines(source: String, comment: CommentSyntax, expected: String) throws {
        let edit = CodeHeader(source: source, comment: comment).markerInsertion(id: "n1")
        let result = try #require(edit.applied(to: source))
        #expect(result == expected)
        #expect(CodeHeader(source: result, comment: comment).marker?.value == "n1")
    }
}
