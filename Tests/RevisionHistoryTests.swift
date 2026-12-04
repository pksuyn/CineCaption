import Foundation
@main struct RevisionHistoryTests {
    static func main() throws {
        var p = Project()
        p.captions = [
            Caption(
                id: 0, number: "1", timing: "00:00:01,000 --> 00:00:02,000", source: "Hello", translation: "오늘\n만나요")
        ]
        p.beginRevision(WholeRevision(request: "첫 요청"))
        p.wholeRevision?.processed = [0]
        p.wholeRevision?.applied = true
        p.beginRevision(WholeRevision(request: "둘째 요청"))
        precondition(p.wholeRevisionHistory?.count == 1)
        precondition(p.wholeRevisionHistory?[0].request == "첫 요청")
        precondition(p.wholeRevisionHistory?[0].applied == true)
        precondition(p.wholeRevision?.processed.isEmpty == true)
        precondition(p.wholeRevision?.request == "둘째 요청")
        let restored = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(p))
        precondition(restored.wholeRevisionHistory?[0].captionCount == 1)
        let legacy = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(Project()))
        precondition(legacy.wholeRevisionHistory == nil)
        let text = "내일\n만나요"
        let json = String(
            data: try JSONSerialization.data(withJSONObject: ["items": [["id": 0, "text": text, "note": "오늘을 내일로 변경"]]]
            ), encoding: .utf8)!
        let items = try APIClient.validate(json, ids: [0], sources: p.captions, preserveLayout: true)
        precondition(items[0].text == text)
        print("PASS: request history roundtrip, legacy loading, independent progress, scoped edit line breaks")
    }
}
