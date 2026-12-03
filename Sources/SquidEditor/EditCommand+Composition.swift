extension EditCommand {

    /// `true` for the commands that continue or cancel a composition instead of committing
    /// it first.
    var isComposition: Bool {
        switch self {
            case .setComposition, .cancelComposition:
                return true
            default:
                return false
        }
    }
}
