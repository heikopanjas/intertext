import CryptoKit
import Foundation
import IntertextText

/// The unsaved edits of one document, for the host to persist so they survive a crash.
///
/// A journal starts from a base text, normally the file as last loaded or saved, and lists
/// the changes since, in order. Intertext never writes it anywhere: the host encodes it, as JSON
/// for example, and stores it where and when it likes; appending only the entries added since
/// the last write is enough. To recover, the host reads the file on disk and passes it with
/// the journal to `LiveWorkspace.open(_:text:version:recovering:)`, which checks that the file
/// is still the base. A document with no copy on disk embeds its base text instead.
public struct RecoveryJournal: Sendable, Equatable, Codable {
    public var document: URL
    /// The SHA-256 digest of the base text, in lowercase hexadecimal.
    public var baseDigest: String
    /// The base text itself, only when the document has no copy on disk to start from.
    public var baseText: String?
    public var entries: [RecoveryEntry]

    /// A journal starting from `base`, embedding it when `embeddingBase` is `true`.
    public init(document: URL, base: String, embeddingBase: Bool = false, entries: [RecoveryEntry] = []) {
        self.document = document
        self.baseDigest = Self.digest(of: base)
        self.baseText = embeddingBase == true ? base : nil
        self.entries = entries
    }

    /// The SHA-256 digest of `text`'s UTF-8 bytes, in lowercase hexadecimal.
    public static func digest(of text: String) -> String {
        return SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    /// The text after every entry, starting from the embedded base text or else from `base`.
    /// `nil` when the starting text isn't the journal's base or an entry doesn't apply.
    public func recoveredText(from base: String) -> String? {
        let start = self.baseText ?? base
        guard Self.digest(of: start) == self.baseDigest else {
            return nil
        }
        var text = TextSnapshot(start)
        for entry in self.entries {
            guard let next = try? text.replacing(entry.replacements) else {
                return nil
            }
            text = next
        }
        return text.string
    }
}
