import Foundation

/// A proposed change to one caption in a film-wide edit.
struct RevisionItem: Codable, Identifiable {
    var id: Int
    var source: String
    var timing: String
    var before: String
    var after: String
    var reason: String
}

/// A film-wide edit request and the changes proposed for it.
struct WholeRevision: Codable {
    var request: String
    var items: [RevisionItem] = []
    var failures: [String] = []
    var processed: [Int] = []
    var applied = false
    var captionCount: Int?
    var changedItems: [RevisionItem] { items.filter { $0.before != $0.after } }
}

/// A first-pass translation kept while the automatic review is pending.
struct ReviewDraft: Codable {
    var context: String
    var captions: [Caption]
    func matches(_ sources: [Caption], context: String) -> Bool {
        self.context == context && captions.count == sources.count
            && zip(captions, sources).allSatisfy {
                $0.id == $1.id && $0.source == $1.source && $0.timing == $1.timing && $1.translation.isEmpty
            }
    }
}
