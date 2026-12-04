import Foundation
@main struct RegisterTests {
    static func main() async throws {
        for bad in ["네가 아버지께 제 얘기 한 적 있어요?", "네가 아버지께\n제 얘기 한 적 있어요?", "너는 어디 가요?", "제가 그랬어.", "제 얘기 한 적 있어?"] {
            precondition(KoreanRegister.issue(bad) != nil, bad)
        }
        for good in [
            "네 알겠습니다", "네 맞아요", "네 있어요", "아버지께 제 얘기 한 적 있어요?", "네 아버지한테 내 얘기 한 적 있어?", "네, 있어요.", "네가 왔어?\n- 네, 왔어요.",
            "‘네가 왔어?’라고 물었어요.", "아버지께 여쭤봐.", "저 집에 누가 있어?", "자네가 그랬어요?", "네가 온다고 했어요.",
        ] { precondition(KoreanRegister.issue(good) == nil, good) }
        func response(_ text: String) throws -> String {
            String(
                data: try JSONSerialization.data(withJSONObject: ["items": [["id": 0, "text": text, "note": ""]]]),
                encoding: .utf8)!
        }
        precondition(KoreanPunctuation.clean("¡아리바 에스파냐!\n(스페인 파시스트 구호)") == "아리바 에스파냐!\n(스페인 파시스트 구호)")
        precondition(SubtitleLayout.format("¿정말이야? ¡그래!") == "정말이야? 그래!")
        let spanish = Caption(
            id: 0, number: "1", timing: "00:00:01,000 --> 00:00:02,000", source: "¡Arriba!", translation: "¡아리바!")
        let exported = try SRT.export([spanish]);
        precondition(exported.contains(spanish.translation) && spanish.source == "¡Arriba!")  // Confirmed text is preserved on export; normalization happens during translation.
        var attempts = 0
        let result = try await TranslationRecovery.perform(onWait: { _ in }, sleep: { _ in }) { correction in
            attempts += 1
            if attempts == 1 { return try APIClient.validate(response("네가 아버지께 제 얘기 한 적 있어요?"), ids: [0]) }
            precondition(correction.contains("혼용") && correction.contains("ID 0"))
            return try APIClient.validate(response("아버지께 제 얘기 한 적 있어요?"), ids: [0])
        }
        precondition(attempts == 2 && result[0].text.contains("있어요"))
        let caption = Caption(
            id: 0, number: "1", timing: "00:00:01,000 --> 00:00:03,000", source: "Hi", translation: "네가 제 얘기 했어요?")
        precondition(SRT.warning(caption).contains("혼용"))
        print(
            "PASS: mixed-register rejection, actual retry path, legacy warning, speaker/quote/third-person exceptions")
    }
}
