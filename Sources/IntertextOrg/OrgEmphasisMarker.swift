/// The character delimiting an org emphasis span. Named after the character,
/// not the meaning it carries — the Normalizer, not this layer, decides that
/// `.asterisk` means "strong" and `.slash` means "emphasis".
public enum OrgEmphasisMarker: Sendable, Equatable {
    case asterisk
    case slash
    case underscore
    case plus
}

extension OrgEmphasisMarker {
    public var character: Character {
        switch self {
            case .asterisk:
                return "*"
            case .slash:
                return "/"
            case .underscore:
                return "_"
            case .plus:
                return "+"
        }
    }

    public init?(character: Character) {
        switch character {
            case "*":
                self = .asterisk
            case "/":
                self = .slash
            case "_":
                self = .underscore
            case "+":
                self = .plus
            default:
                return nil
        }
    }
}
