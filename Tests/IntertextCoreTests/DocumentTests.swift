import XCTest

@testable import IntertextCore

final class DocumentTests: XCTestCase {
    func testDocumentDefaultsToEmptyMetadataAndBlocks() {
        let document = Document()

        XCTAssertEqual(document.metadata, Metadata())
        XCTAssertTrue(document.blocks.isEmpty)
    }

    func testSourceSpanStoresStableLocations() {
        let start = SourceLocation(utf8Offset: 0, line: 1, column: 1)
        let end = SourceLocation(utf8Offset: 5, line: 1, column: 6)
        let span = SourceSpan(start: start, end: end)

        XCTAssertEqual(span.start, start)
        XCTAssertEqual(span.end, end)
    }
}
