import IntertextCore
import IntertextIndex

/// A source edit for one workspace file.
public struct FileEdit: Sendable, Equatable {
    public var file: FileKey
    public var edit: SourceEdit

    public init(file: FileKey, edit: SourceEdit) {
        self.file = file
        self.edit = edit
    }
}
