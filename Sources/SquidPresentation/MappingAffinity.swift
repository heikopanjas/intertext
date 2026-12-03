/// Which side wins where a position touches two places: hidden markup between two runs, the
/// boundary between two runs, or the inside of a normalized CRLF.
public enum MappingAffinity: Sendable, Hashable {
    /// The side before the position: the end of the preceding run.
    case preceding
    /// The side after the position: the start of the following run.
    case following
}
