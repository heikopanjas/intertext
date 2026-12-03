import Foundation

/// Keeps the newest annotations of one document, kind by kind, and says when they are stale.
///
/// Analysis answers arrive late and out of order while editing continues. The tracker
/// replaces a kind only with annotations for the same or a newer revision than the ones it
/// holds, so a late answer for an older revision never replaces newer annotations. An answer
/// for the same revision replaces the held one, since an analysis may report again. The
/// source text stays with the session; annotations are never the only copy of anything.
public struct AnnotationTracker: Sendable {
    public let document: URL
    /// The newest source revision the tracker knows of.
    public private(set) var sourceRevision: SourceRevision?
    public private(set) var symbols: SymbolOutline?
    public private(set) var tokens: [TokenClassification]?
    public private(set) var diagnostics: [AnalysisDiagnostic]?
    private var revisions: [AnnotationKind: SourceRevision] = [:]

    public init(document: URL) {
        self.document = document
    }

    /// The revision the held annotations of `kind` describe; `nil` when there are none.
    public func revision(of kind: AnnotationKind) -> SourceRevision? {
        return self.revisions[kind]
    }

    /// Whether the annotations of `kind` exist and describe the newest known revision.
    public func status(of kind: AnnotationKind) -> AnnotationStatus {
        guard let revision = self.revisions[kind] else {
            return .unavailable
        }
        return revision == self.sourceRevision ? .current : .stale(revision)
    }

    /// Records that the source reached `revision`, which makes older annotations stale.
    /// Older revisions are ignored.
    public mutating func sourceChanged(to revision: SourceRevision) -> Void {
        if self.sourceRevision.map({ revision > $0 }) != false {
            self.sourceRevision = revision
        }
    }

    /// Offers finished annotations. Returns the kinds they replaced: none when they are for
    /// another document, and only the kinds they contain whose held annotations aren't newer.
    public mutating func offer(_ annotations: SourceAnnotations) -> Set<AnnotationKind> {
        guard annotations.document == self.document else {
            return []
        }
        let revision = annotations.revision
        var replaced: Set<AnnotationKind> = []
        if let symbols = annotations.symbols, self.accepts(.symbols, at: revision) == true {
            self.symbols = symbols
            replaced.insert(.symbols)
        }
        if let tokens = annotations.tokens, self.accepts(.tokens, at: revision) == true {
            self.tokens = tokens
            replaced.insert(.tokens)
        }
        if let diagnostics = annotations.diagnostics, self.accepts(.diagnostics, at: revision) == true {
            self.diagnostics = diagnostics
            replaced.insert(.diagnostics)
        }
        for kind in replaced {
            self.revisions[kind] = revision
        }
        self.sourceChanged(to: revision)
        return replaced
    }

    private func accepts(_ kind: AnnotationKind, at revision: SourceRevision) -> Bool {
        return self.revisions[kind].map { revision >= $0 } != false
    }
}
