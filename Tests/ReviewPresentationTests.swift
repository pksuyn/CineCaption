import Foundation
@main struct ReviewPresentationTests {
    static func main() throws {
        let manual = "오늘\n저녁에 만나요."
        var c = Caption(
            id: 0, number: "1", timing: "00:00:01,000 --> 00:00:03,000", source: "See you tonight", translation: manual)
        precondition(CaptionFilter.all.matches(c))
        precondition(CaptionFilter.lineBreak.matches(c))
        precondition(CaptionFilter.singleSpeakerLineBreak.matches(c))
        c.note = "확인"; precondition(CaptionFilter.review.matches(c))
        c.source = "Hello\n- Bye"
        precondition(!CaptionFilter.singleSpeakerLineBreak.matches(c))
        c.source = "Hello"; c.translation = "— 안녕\n— 잘 가"
        precondition(!CaptionFilter.singleSpeakerLineBreak.matches(c))
        c.translation = "안녕"; precondition(!CaptionFilter.lineBreak.matches(c))
        c.translation = manual
        let unchanged = RevisionItem(
            id: 0, source: c.source, timing: c.timing, before: manual, after: manual, reason: "메모만 변경")
        var second = c; second.id = 1; second.number = "2"
        let changed = RevisionItem(
            id: 1, source: second.source, timing: second.timing, before: manual, after: "내일\n저녁에 만나요.", reason: "날짜 수정")
        var p = Project(); p.captions = [c, second]
        p.wholeRevision = WholeRevision(request: "수정", items: [unchanged, changed], processed: [0, 1])
        precondition(p.wholeRevision!.changedItems.map(\.id) == [1])
        try WholeEdit.apply(to: &p)
        precondition(p.captions[0].translation == manual)
        precondition(p.captions[1].translation == changed.after)
        let restored = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(p))
        precondition(restored.captions == p.captions)
        let exported = try SRT.parse(SRT.export(restored.captions))
        precondition(exported[0].source == manual)
        let json = String(
            data: try JSONSerialization.data(withJSONObject: ["items": [["id": 0, "text": manual, "note": "메모"]]]),
            encoding: .utf8)!
        let validated = try APIClient.validate(json, ids: [0], sources: [c])
        precondition(validated[0].text == manual)
        print(
            "PASS: four filters, multi-speaker exclusion, changed-only comparison, exact apply/reload/export and unchanged API response line breaks"
        )
    }
}
