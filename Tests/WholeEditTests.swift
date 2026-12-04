import Foundation
@main struct WholeEditTests {
    static func main() throws {
        var p = Project()
        p.captions = [
            Caption(id: 0, number: "1", timing: "00:00:01,000 --> 00:00:02,000", source: "Hello", translation: "안녕"),
            Caption(id: 1, number: "2", timing: "00:00:02,000 --> 00:00:03,000", source: "Bye", translation: "잘 가"),
        ]
        let a = RevisionItem(
            id: 0, source: "Hello", timing: p.captions[0].timing, before: "안녕", after: "안녕하세요", reason: "존댓말")
        let b = RevisionItem(
            id: 1, source: "Bye", timing: p.captions[1].timing, before: "잘 가", after: "안녕히 가세요", reason: "존댓말")
        p.wholeRevision = WholeRevision(request: "존댓말로", items: [a, b], failures: [], processed: [0, 1])
        precondition(WholeEdit.shouldResume(p.wholeRevision, request: "  존댓말로\n"))
        precondition(!WholeEdit.shouldResume(p.wholeRevision, request: "반말로"))
        precondition(!WholeEdit.shouldResume(nil, request: "존댓말로"))
        let data = try JSONEncoder().encode(p)
        var restored = try JSONDecoder().decode(Project.self, from: data)
        precondition(restored.wholeRevision?.items.count == 2)
        precondition(restored.captions[0].translation == "안녕")
        restored.captions[1].translation = "직접 수정"
        do { try WholeEdit.apply(to: &restored); fatalError("stale write") } catch is AppError {}
        precondition(restored.captions[0].translation == "안녕")
        try WholeEdit.apply(to: &p)
        precondition(p.captions[0].translation == "안녕하세요" && p.captions[1].translation == "안녕히 가세요")
        precondition(!WholeEdit.shouldResume(p.wholeRevision, request: "존댓말로"))
        precondition(p.wholeRevision?.applied == true && p.captions[0].source == "Hello")
        do { try WholeEdit.apply(to: &p); fatalError("double apply") } catch is AppError {}
        var partial = try JSONDecoder().decode(Project.self, from: data)
        partial.wholeRevision?.items = [a]; partial.wholeRevision?.processed = [0];
        partial.wholeRevision?.failures = ["2: failed"]
        try WholeEdit.apply(to: &partial)
        precondition(partial.captions[1].translation == "잘 가")
        var legacy = try JSONSerialization.jsonObject(with: data) as! [String: Any];
        legacy.removeValue(forKey: "wholeRevision")
        let old = try JSONDecoder().decode(Project.self, from: JSONSerialization.data(withJSONObject: legacy))
        precondition(old.wholeRevision == nil && old.captions.count == 2)
        print(
            "PASS: whole-edit preview persistence, atomic conflict prevention, explicit apply, partial failures preserve originals, legacy compatibility"
        )
    }
}
