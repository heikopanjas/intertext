import Testing

@testable import IntertextCore

/// Ordering of `SourceRevision`.
struct SourceRevisionTests {

    @Test
    func revisionsIncrease() {
        #expect(SourceRevision.initial < SourceRevision.initial.next)
        #expect(SourceRevision.initial.next.value == 1)
        #expect((SourceRevision(3) < SourceRevision(2)) == false)
    }
}
