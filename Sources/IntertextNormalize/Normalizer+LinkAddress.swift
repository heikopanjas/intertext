import Foundation
import IntertextCore

/// Parses each format's link destination syntax into a format-neutral `LinkAddress`.
///
/// `id:` and `file:` are recognized before any other URL scheme, so `id:` never becomes an
/// external URL.
extension Normalizer {
    /// org rules: `id:X`; `file:PATH` and `file:PATH::SEARCH`; an untyped link is a path only
    /// when it starts with `/`, `./`, or `../`, as in org; other `scheme:` links are URLs; any
    /// other untyped link searches the linking document.
    func orgLinkAddress(_ target: String) -> LinkAddress {
        if target.hasPrefix("id:") == true {
            return .id(String(target.dropFirst(3)))
        }
        if target.hasPrefix("file:") == true {
            return Self.orgPathAddress(target.dropFirst(5))
        }
        if target.hasPrefix("/") == true || target.hasPrefix("./") == true || target.hasPrefix("../") == true {
            return Self.orgPathAddress(Substring(target))
        }
        if Self.hasURLScheme(target) == true {
            return .url(target)
        }
        return .anchor(Self.orgSearchAnchor(Substring(target)))
    }

    /// Markdown rules: `id:X`; `#fragment` in the linking document; `file:PATH` (but not a
    /// `file://` URL); other `scheme:` links are URLs; anything else is a path with an optional
    /// `#fragment`. Paths and fragments are percent-decoded.
    func markdownLinkAddress(_ destination: String) -> LinkAddress {
        if destination.hasPrefix("id:") == true {
            return .id(String(destination.dropFirst(3)))
        }
        if destination.hasPrefix("#") == true {
            return .anchor(.slug(Self.percentDecoded(destination.dropFirst())))
        }
        if destination.hasPrefix("file:") == true, destination.hasPrefix("file://") == false {
            return Self.markdownPathAddress(destination.dropFirst(5))
        }
        if Self.hasURLScheme(destination) == true {
            return .url(destination)
        }
        return Self.markdownPathAddress(Substring(destination))
    }

    private static func orgPathAddress(_ value: Substring) -> LinkAddress {
        guard let separator = value.firstRange(of: "::") else {
            return .path(String(value), anchor: nil)
        }
        let search = value[separator.upperBound...]
        return .path(String(value[..<separator.lowerBound]), anchor: search.isEmpty == true ? nil : Self.orgSearchAnchor(search))
    }

    private static func orgSearchAnchor(_ search: Substring) -> Anchor {
        if search.first == "*" {
            return .headingTitle(String(search.dropFirst()))
        }
        if search.first == "#" {
            return .customID(String(search.dropFirst()))
        }
        return .name(String(search))
    }

    private static func markdownPathAddress(_ value: Substring) -> LinkAddress {
        guard let hash = value.firstIndex(of: "#") else {
            return .path(Self.percentDecoded(value), anchor: nil)
        }
        let fragment = value[value.index(after: hash)...]
        return .path(Self.percentDecoded(value[..<hash]), anchor: fragment.isEmpty == true ? nil : .slug(Self.percentDecoded(fragment)))
    }

    private static func percentDecoded(_ value: Substring) -> String {
        return value.removingPercentEncoding ?? String(value)
    }

    /// Whether `value` starts with an RFC 3986 scheme: a letter, then letters, digits, `+`,
    /// `-`, or `.`, then `:`.
    private static func hasURLScheme(_ value: String) -> Bool {
        guard let colon = value.firstIndex(of: ":"), let first = value.first, first.isASCII == true, first.isLetter == true else {
            return false
        }
        return value[..<colon].allSatisfy { $0.isASCII == true && ($0.isLetter == true || $0.isNumber == true || $0 == "+" || $0 == "-" || $0 == ".") }
    }
}
