extension Link {
    /// This link with every source position in it moved by `shift`.
    package func shifted(by shift: SourceShift) -> Link {
        var link = self
        link.label = self.label.map { $0.shifted(by: shift) }
        link.span = shift.apply(to: self.span)
        link.destinationSpan = shift.apply(to: self.destinationSpan)
        return link
    }
}
