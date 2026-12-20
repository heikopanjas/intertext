/// Line height expressed as either a multiplier or an absolute value.
public enum LineHeight: Sendable, Equatable {
    case multiple(Double)
    case fixed(Double)
}
