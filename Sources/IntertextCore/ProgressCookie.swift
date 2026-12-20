/// org's statistics cookie on a heading or list item, such as `[2/3]` or `[66%]`, which counts
/// the checked checkboxes among the direct children. The counts live in the source; the
/// cookie only says where and in which form.
public struct ProgressCookie: Sendable, Equatable {
    /// The form of a cookie.
    public enum Kind: Sendable, Equatable {
        /// `[n/m]`, or `[/]` before it was first counted.
        case fraction
        /// `[n%]`, or `[%]` before it was first counted.
        case percent
    }

    public var kind: Kind
    /// The whole cookie, brackets included.
    public var span: SourceSpan?

    public init(kind: Kind, span: SourceSpan? = nil) {
        self.kind = kind
        self.span = span
    }
}

extension ProgressCookie {
    /// The kind of cookie `text` is, when all of it is one: `[/]`, `[n/m]`, `[%]`, or `[n%]`,
    /// with `n` and `m` ASCII digits.
    public static func kind(of text: Substring) -> Kind? {
        guard text.count >= 3, text.first == "[", text.last == "]" else {
            return nil
        }
        let inner = text.dropFirst().dropLast()
        if inner == "/" {
            return .fraction
        }
        if inner.last == "%", inner.dropLast().allSatisfy(\.isASCIIDigit) == true {
            return .percent
        }
        let parts = inner.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2, parts.allSatisfy({ $0.isEmpty == false && $0.allSatisfy(\.isASCIIDigit) }) == true else {
            return nil
        }
        return .fraction
    }
}

extension Character {
    /// Whether this is one of the ASCII digits `0` to `9`.
    fileprivate var isASCIIDigit: Bool {
        return self.isASCII == true && self.isNumber == true
    }
}
