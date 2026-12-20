extension Diagnostic {
    /// This diagnostic with its span moved by `shift`.
    package func shifted(by shift: SourceShift) -> Diagnostic {
        var diagnostic = self
        diagnostic.span = shift.apply(to: self.span)
        return diagnostic
    }
}
