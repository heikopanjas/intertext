/// How digits are drawn: lining figures sit on the baseline at cap height, old-style figures
/// rise and descend like lowercase letters. Frontends map it to their font feature.
public enum NumberStyle: Sendable, Equatable {
    case lining
    case oldStyle
}
