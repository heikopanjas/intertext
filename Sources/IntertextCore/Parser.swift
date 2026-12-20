/// A parser that converts source text into a strongly typed representation.
public protocol Parser {
    associatedtype Output

    func parse(_ source: String) throws -> Output
}
