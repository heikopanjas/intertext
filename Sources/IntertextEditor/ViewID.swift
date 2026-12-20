/// Identifies a view in an `EditingSession`. A session numbers its views in the order it
/// opens them and never reuses a number, so replaying the same commands gives the same IDs.
public struct ViewID: Sendable, Hashable {
    public let value: Int

    init(_ value: Int) {
        self.value = value
    }
}
