import IntertextCore
import IntertextIndex

/// What a new link or transclusion points at.
public enum LinkDestination: Sendable, Equatable {
    case document(FileKey)
    /// The heading, paragraph, list, or code block whose span in the file's document is `span`.
    case element(FileKey, span: SourceSpan)
    /// The list item whose span is `span`. A list with one item has the same span as that
    /// item, so items are named separately from blocks.
    case listItem(FileKey, span: SourceSpan)
}
