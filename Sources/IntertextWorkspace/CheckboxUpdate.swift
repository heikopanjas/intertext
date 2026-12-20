import IntertextCore

/// The checkbox states and cookie texts one toggle changes, keyed by each checkbox's offset.
struct CheckboxUpdate {
    let isOrg: Bool
    private var states: [Int: CheckboxState] = [:]
    private var replacements: [(span: SourceSpan, text: String)] = []

    init(isOrg: Bool) {
        self.isOrg = isOrg
    }

    /// The item's state after the changes so far; `nil` when it has no checkbox.
    func state(of item: ListItem) -> CheckboxState? {
        return item.checkboxSpan.flatMap { self.states[$0.start.utf8Offset] } ?? item.checkbox
    }

    mutating func set(_ item: ListItem, to state: CheckboxState) -> Void {
        if let span = item.checkboxSpan, self.state(of: item) != state {
            self.states[span.start.utf8Offset] = state
            self.replacements.append((span, self.text(for: state)))
        }
    }

    /// Sets the parent's checkbox from its children and recounts its cookie.
    mutating func follow(_ parent: ListItem, children: [ListItem]) -> Void {
        let states = children.compactMap(self.state(of:))
        if parent.checkbox != nil, states.isEmpty == false {
            if states.allSatisfy({ $0 == .checked }) == true {
                self.set(parent, to: .checked)
            }
            else if states.allSatisfy({ $0 == .unchecked }) == true {
                self.set(parent, to: .unchecked)
            }
            else {
                self.set(parent, to: .partial)
            }
        }
        self.recount(parent.progress, over: children)
    }

    /// Writes the checked and total counts of the children's checkboxes into the cookie.
    mutating func recount(_ cookie: ProgressCookie?, over children: [ListItem]) -> Void {
        guard let cookie = cookie, let span = cookie.span else {
            return
        }
        let states = children.compactMap(self.state(of:))
        let checked = states.filter { $0 == .checked }.count
        switch cookie.kind {
            case .fraction:
                self.replacements.append((span, "[\(checked)/\(states.count)]"))
            case .percent:
                self.replacements.append((span, "[\(states.isEmpty == true ? 0 : 100 * checked / states.count)%]"))
        }
    }

    private func text(for state: CheckboxState) -> String {
        switch state {
            case .unchecked:
                return "[ ]"
            case .checked:
                return self.isOrg == true ? "[X]" : "[x]"
            case .partial:
                return "[-]"
        }
    }

    /// One replacement from the first changed byte to the last; unchanged cookies are left
    /// out, and the toggled checkbox always changes.
    func edit(in source: String) -> SourceEdit {
        let bytes = Array(source.utf8)
        let changes = self.replacements
            .filter { String(decoding: bytes[$0.span.start.utf8Offset ..< $0.span.end.utf8Offset], as: UTF8.self) != $0.text }
            .sorted { $0.span.start.utf8Offset < $1.span.start.utf8Offset }
        let start = changes[0].span.start
        var cursor = start.utf8Offset
        var replacement = ""
        for change in changes {
            replacement += String(decoding: bytes[cursor ..< change.span.start.utf8Offset], as: UTF8.self) + change.text
            cursor = change.span.end.utf8Offset
        }
        return SourceEdit(range: SourceSpan(start: start, end: changes[changes.count - 1].span.end), replacement: replacement)
    }
}
