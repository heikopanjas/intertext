/// The character delimiting an org literal (non-recursive) span. Named after
/// the character, not the meaning — both markers normalize to `Inline.code`.
public enum OrgLiteralMarker: Sendable, Equatable {
    case tilde
    case equals
}

extension OrgLiteralMarker {
    public var character: Character {
        switch self {
            case .tilde:
                return "~"
            case .equals:
                return "="
        }
    }

    public init?(character: Character) {
        switch character {
            case "~":
                self = .tilde
            case "=":
                self = .equals
            default:
                return nil
        }
    }
}
