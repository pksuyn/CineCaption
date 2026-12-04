import Foundation
@main struct LayoutTests {
    static func main() throws {
        func words(_ s: String) -> [String] { s.split(whereSeparator: { $0.isWhitespace }).map(String.init) }
        let long = "오늘 저녁에 우리 모두 함께 만나서 앞으로 어떻게 할지 천천히 이야기해 보자."
        let wrapped = SubtitleLayout.format(long)
        precondition(wrapped.contains("\n") && words(wrapped) == words(long))
        precondition(wrapped.split(separator: "\n").allSatisfy { $0.count <= 23 })
        precondition(SubtitleLayout.format(wrapped) == wrapped)
        let awkward = "우리가 탈영하면 죽을\n거라고 믿게 하려고 하지만,"
        precondition(SubtitleLayout.format(awkward) == "우리가 탈영하면 죽을 거라고\n믿게 하려고 하지만,")
        precondition(SubtitleLayout.phraseUnits(["할", "수", "있어요"]) == ["할 수 있어요"])
        precondition(SubtitleLayout.phraseUnits(["믿게", "하려고"]) == ["믿게 하려고"])
        precondition(SubtitleLayout.format(SubtitleLayout.format(awkward)) == SubtitleLayout.format(awkward))
        let title = "페데리코 가르시아 로르카의 『검은 공』과 기타 작품에서"
        let titleOut = SubtitleLayout.format(title)
        precondition(titleOut == "페데리코 가르시아 로르카의\n『검은 공』과 기타 작품에서")
        precondition(SubtitleLayout.format(titleOut) == titleOut)
        let unfinished = "페데리코 가르시아 로르카의『검은\n공과 기타 작품에서"
        precondition(!SubtitleLayout.format(unfinished).contains("검은\n공"))
        precondition(
            SubtitleLayout.format(unfinished).filter { !$0.isWhitespace } == unfinished.filter { !$0.isWhitespace })
        precondition(SubtitleLayout.phraseUnits(["『아주", "긴", "작품", "제목』을"]) == ["『아주 긴 작품 제목』을"])
        let dialogue = "- 지금 어디로 가는 거야?\n- 집에 가는 중이야."
        precondition(SubtitleLayout.format(dialogue) == dialogue && SubtitleLayout.speakerCount(dialogue) == 2)
        let tagged = "<font color=\"white\"><i>오늘 저녁에 우리 모두 함께 만나서 앞으로 어떻게 할지 천천히 이야기해 보자.</i></font>"
        let tagOut = SubtitleLayout.format(tagged)
        precondition(!tagOut.contains("<") && !tagOut.contains(">") && words(tagOut) == words(long))
        let examples = [
            ("스페인 국민 여러분, 여기는\n라디오 나시오날입니다.", "스페인 국민 여러분,\n여기는 라디오 나시오날입니다."),
            ("우리 이탈리아 동지들은 이미\n스페인으로 향하고 있습니다...", "우리 이탈리아 동지들은\n이미 스페인으로 향하고 있습니다..."),
            ("본 카지노 위원회에서 귀하의\n회원 가입 신청을 심사했습니다.", "본 카지노 위원회에서\n귀하의 회원 가입 신청을 심사했습니다."),
            ("카지노 회원 신청했다가 검은\n공(배제의 낙인) 찍혀서 쫓겨났어.", "카지노 회원 신청했다가\n검은 공(배제의 낙인) 찍혀서 쫓겨났어."),
            ("<i>아리바 에스파냐!</i>", "아리바 에스파냐!"),
            ("이번엔 진짜 신나 보이네. 네가\n이렇게 밝게 말하는 거 오랜만이야.", "이번엔 진짜 신나 보이네.\n네가 이렇게 밝게 말하는 거 오랜만이야."),
            ("아닙니다. 로페스 아스쿠나\n님은 어제 돌아가셨습니다.", "아닙니다. 로페스 아스쿠나님은\n어제 돌아가셨습니다."),
        ]
        for (input, expected) in examples {
            let actual = SubtitleLayout.format(input)
            precondition(actual == expected, "Unexpected wrap: \(actual)")
            precondition(SubtitleLayout.format(actual) == actual)
        }
        let sentences = "그리고 거기서 그 모든 건 헛소문일\n뿐이라고 말해. 네가 진짜 남자라고 해."
        precondition(SubtitleLayout.format(sentences) == "그리고 거기서 그 모든 건 헛소문일 뿐이라고 말해.\n네가 진짜 남자라고 해.")
        let veryLong = Array(repeating: "의미를 유지하면서 긴 문장을 검토합니다", count: 4).joined(separator: " ")
        let twoLines = SubtitleLayout.format(veryLong)
        precondition(twoLines.components(separatedBy: "\n").count == 2 && words(twoLines) == words(veryLong))
        precondition(SubtitleLayout.format(twoLines) == twoLines)
        let unbroken = String(repeating: "가", count: 50)
        precondition(SubtitleLayout.format(unbroken) == unbroken)
        var c = Caption(
            id: 0, number: "7", timing: "00:00:01,250 --> 00:00:03,999", source: "- Hello\n- Bye", translation: long)
        let out = try SRT.parse(SRT.export([c]))
        precondition(out[0].timing == c.timing && out[0].source == long)
        // Export and project reload must preserve the user's exact line boundaries.
        for manual in ["스페인 국민 여러분,\n여기는 라디오 나시오날입니다.", "오늘\n저녁에 만나요.", "첫째 줄\n둘째 줄\n셋째 줄"] {
            c.translation = manual
            let restored = try JSONDecoder().decode(Caption.self, from: JSONEncoder().encode(c))
            precondition(restored.translation == manual)
            let exported = try SRT.parse(SRT.export([restored]))
            precondition(exported[0].source == manual)
        }
        func json(_ s: String) throws -> String {
            String(
                data: try JSONSerialization.data(withJSONObject: ["items": [["id": 0, "text": s, "note": ""]]]),
                encoding: .utf8)!
        }
        do {
            _ = try APIClient.validate(json("안녕 잘 가"), ids: [0], sources: [c]); fatalError("Lost speakers accepted")
        } catch is OutputFailure {}
        c.source = "Juan...\n- ¿Sí?"
        precondition(SubtitleLayout.speakerCount(c.source) == 2)
        do {
            _ = try APIClient.validate(json("후안..."), ids: [0], sources: [c]); fatalError("Unmarked first speaker lost")
        } catch is OutputFailure {}
        precondition(SubtitleLayout.speakerCount("one long\nwrapped sentence") == 0)
        let valid = try APIClient.validate(json("- 안녕\n- 잘 가"), ids: [0], sources: [c])
        precondition(valid[0].text == "- 안녕\n- 잘 가")
        c.source = "Hello"; c.translation = unbroken
        precondition(!SRT.warning(c).isEmpty)
        print(
            "PASS: line wrapping, word/tag preservation, idempotence, speaker validation, long unbroken token warning, export timing"
        )
    }
}
