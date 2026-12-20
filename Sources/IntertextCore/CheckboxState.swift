/// The state of a list item's checkbox: org's `[ ]`, `[X]`, and `[-]`, Markdown's `[ ]` and
/// `[x]`.
public enum CheckboxState: Sendable, Equatable {
    case unchecked
    case checked
    /// Some of the item's child checkboxes are checked; org only.
    case partial
}
