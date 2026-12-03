/// Whether the annotations of one kind describe the current source.
public enum AnnotationStatus: Sendable, Equatable {
    /// No analysis has produced this kind yet.
    case unavailable
    /// The annotations describe the newest known source revision.
    case current
    /// The annotations describe an older revision, given here; their ranges may no longer
    /// match the text.
    case stale(SourceRevision)
}
