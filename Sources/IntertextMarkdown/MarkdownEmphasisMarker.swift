/// The delimiter run that opened a Markdown emphasis span. One field, four
/// legal states — not a separate "strength" + "delimiter character" pair,
/// which would make `emphasis.strength == .emphasis` readable and illegal
/// combinations (e.g. asterisk paired with double-underscore) representable.
public enum MarkdownEmphasisMarker: Sendable, Equatable {
    case asterisk
    case doubleAsterisk
    case underscore
    case doubleUnderscore
}

extension MarkdownEmphasisMarker {
    public var character: Character {
        switch self {
            case .asterisk, .doubleAsterisk:
                return "*"
            case .underscore, .doubleUnderscore:
                return "_"
        }
    }

    public var length: Int {
        switch self {
            case .asterisk, .underscore:
                return 1
            case .doubleAsterisk, .doubleUnderscore:
                return 2
        }
    }
}
