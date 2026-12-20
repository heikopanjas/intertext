import IntertextCore

extension DocumentIndex {
    /// Indexes `document`, a file's normalized document, as the current content of `file`,
    /// replacing what was indexed for it.
    ///
    /// Costs time proportional to the file's own links plus the links that depend on what
    /// changed: this file's path and every ID it gained or lost.
    public mutating func update(file: FileKey, document: Document) -> Void {
        let previousIDs = self.claims(of: file).map(\.id)
        self.removeContributions(of: file)
        let entry = IndexedFile(file: file, document: document)
        self.entries[file] = entry
        for (id, claim) in self.claims(of: file) {
            self.idClaims[id, default: []].insert(claim)
        }
        self.indexLinks(of: entry, in: file)
        self.reresolve(Self.affectedKeys(file: file, ids: previousIDs + self.claims(of: file).map(\.id)), except: file)
    }

    /// Removes `file` and re-resolves every link that named it or one of its IDs. Nothing
    /// happens when `file` isn't indexed.
    public mutating func remove(file: FileKey) -> Void {
        let previousIDs = self.claims(of: file).map(\.id)
        self.removeContributions(of: file)
        self.entries[file] = nil
        self.reresolve(Self.affectedKeys(file: file, ids: previousIDs), except: file)
    }

    private static func affectedKeys(file: FileKey, ids: [String]) -> Set<AddressKey> {
        return Set(ids.map(AddressKey.id)).union([.file(file)])
    }

    private mutating func removeContributions(of file: FileKey) -> Void {
        for (index, link) in self.links(from: file).enumerated() {
            self.unregister(link, at: LinkLocation(file: file, index: index))
        }
        self.linksBySource[file] = nil
        for (id, claim) in self.claims(of: file) {
            Self.remove(claim, from: &self.idClaims, key: id)
        }
    }

    private mutating func indexLinks(of entry: IndexedFile, in file: FileKey) -> Void {
        var links: [DocumentLink] = []
        for (index, prototype) in entry.links.enumerated() {
            let resolution = self.resolve(prototype.address, from: file)
            var indexed = prototype
            indexed.target = resolution.target
            indexed.targetSpan = resolution.span
            links.append(indexed)
            self.register(indexed, at: LinkLocation(file: file, index: index))
        }
        self.linksBySource[file] = links
    }

    /// Re-resolves the links of other files registered under `keys`.
    private mutating func reresolve(_ keys: Set<AddressKey>, except file: FileKey) -> Void {
        var locations: Set<LinkLocation> = []
        for key in keys {
            locations.formUnion(self.linksByAddress[key] ?? [])
        }
        for location in locations where location.file != file {
            var link = self.link(at: location)
            if let target = link.target.file {
                Self.remove(location, from: &self.linksByTarget, key: target)
            }
            let resolution = self.resolve(link.address, from: location.file)
            link.target = resolution.target
            link.targetSpan = resolution.span
            self.linksBySource[location.file]?[location.index] = link
            if let target = resolution.target.file {
                self.linksByTarget[target, default: []].insert(location)
            }
        }
    }

    private mutating func register(_ link: DocumentLink, at location: LinkLocation) -> Void {
        if let target = link.target.file {
            self.linksByTarget[target, default: []].insert(location)
        }
        if let key = AddressKey(link.address, from: location.file) {
            self.linksByAddress[key, default: []].insert(location)
        }
    }

    private mutating func unregister(_ link: DocumentLink, at location: LinkLocation) -> Void {
        if let target = link.target.file {
            Self.remove(location, from: &self.linksByTarget, key: target)
        }
        if let key = AddressKey(link.address, from: location.file) {
            Self.remove(location, from: &self.linksByAddress, key: key)
        }
    }

    /// Removes `element` from the set under `key`, dropping the key once its set is empty, so
    /// two indexes with the same content compare equal.
    private static func remove<Key: Hashable, Element: Hashable>(_ element: Element, from map: inout [Key: Set<Element>], key: Key) -> Void {
        map[key]?.remove(element)
        if map[key]?.isEmpty == true {
            map[key] = nil
        }
    }
}
