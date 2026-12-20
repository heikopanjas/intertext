/// The code unit an external position counts columns in, as negotiated with a language
/// server (LSP `PositionEncodingKind`).
public enum PositionEncoding: Sendable, Equatable {
    /// UTF-8 bytes.
    case utf8
    /// UTF-16 code units; a scalar outside the Basic Multilingual Plane counts two. LSP's
    /// default.
    case utf16
}
