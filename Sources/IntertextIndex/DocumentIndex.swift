import IntertextCore

/// An incrementally updated index of files, the IDs they claim, and their links.
///
/// Files are keyed by ``FileKey``, separately from the IDs they claim, so duplicate or missing
/// IDs never merge entries. Every link is kept three ways: by its source file, by its resolved
/// target's file, and by the name it depends on (a resolved path or a raw ID). An update
/// re-resolves exactly the links whose name it changed, so the result always equals indexing
/// every file from scratch.
public struct DocumentIndex: Sendable, Equatable {
    var entries: [FileKey: IndexedFile] = [:]
    /// Every claim on each ID; more than one claim makes the ID ambiguous.
    var idClaims: [String: Set<IDClaim>] = [:]
    var linksBySource: [FileKey: [DocumentLink]] = [:]
    var linksByTarget: [FileKey: Set<LinkLocation>] = [:]
    var linksByAddress: [AddressKey: Set<LinkLocation>] = [:]

    public init() {}

    /// Every indexed file, sorted.
    public var files: [FileKey] {
        return self.entries.keys.sorted()
    }

    /// The summary of `file`, or `nil` when it isn't indexed.
    public func summary(of file: FileKey) -> DocumentSummary? {
        return self.entries[file]?.summary
    }

    /// Every ID that a document, heading, or fragment claims, in no order, for hosts that offer or
    /// compare IDs in their own way, such as whatever their case.
    public var ids: [String] {
        return Array(self.idClaims.keys)
    }

    /// The files that claim `id` for the document or one of its headings, sorted.
    public func files(claimingID id: String) -> [FileKey] {
        return Set((self.idClaims[id] ?? []).map(\.file)).sorted()
    }

    /// The links written in `file`, in document order.
    public func links(from file: FileKey) -> [DocumentLink] {
        return self.linksBySource[file] ?? []
    }

    /// The links that currently resolve into `file`, sorted by source file and position.
    /// Backlinks to one heading are those whose target names it.
    public func backlinks(to file: FileKey) -> [DocumentLink] {
        return (self.linksByTarget[file] ?? []).sorted().map(self.link(at:))
    }

    /// Every link that doesn't resolve, sorted by source file and position.
    public var brokenLinks: [DocumentLink] {
        var broken: [DocumentLink] = []
        for (_, links) in self.linksBySource.sorted(by: { $0.key < $1.key }) {
            for link in links {
                if case .unresolved = link.target {
                    broken.append(link)
                }
            }
        }
        return broken
    }

    /// Warnings for the IDs `file` claims that another document or heading claims too.
    public func diagnostics(for file: FileKey) -> [Diagnostic] {
        var diagnostics: [Diagnostic] = []
        for (id, claim) in self.claims(of: file) {
            if let count = self.idClaims[id]?.count, count > 1 {
                let message = "duplicate ID '\(id)': \(count) documents, headings, or blocks claim it, so id: links to it are ambiguous"
                diagnostics.append(Diagnostic(severity: .warning, message: message, span: claim.span))
            }
        }
        return diagnostics
    }

    func link(at location: LinkLocation) -> DocumentLink {
        return self.links(from: location.file)[location.index]
    }

    /// The IDs `file` claims, with each claim, document ID first, then headings in order.
    func claims(of file: FileKey) -> [(id: String, claim: IDClaim)] {
        guard let entry = self.entries[file] else {
            return []
        }
        var claims: [(id: String, claim: IDClaim)] = []
        if let id = entry.summary.id {
            claims.append((id.rawValue, .document(file)))
        }
        for (ordinal, id) in entry.headingIDs.enumerated() {
            claims.append((id, .heading(file, ordinal: ordinal, span: entry.headingIDSpans[ordinal])))
        }
        for (ordinal, id) in entry.fragmentIDs.enumerated() {
            claims.append((id, .fragment(file, ordinal: ordinal, span: entry.fragmentIDSpans[ordinal])))
        }
        return claims
    }
}
