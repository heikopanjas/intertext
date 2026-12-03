/// One kind of annotation, tracked separately because analyses deliver them separately.
public enum AnnotationKind: Sendable, Hashable, CaseIterable {
    case symbols
    case tokens
    case diagnostics
}
