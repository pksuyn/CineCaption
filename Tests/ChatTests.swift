import Foundation
@main struct ChatTests {
    static func main() throws {
        let legacy = Data(
            #"{"id":0,"number":"1","timing":"00:00:01,000 --> 00:00:03,000","source":"Hello","translation":"안녕","note":"검토"}"#
                .utf8)
        var caption = try JSONDecoder().decode(Caption.self, from: legacy)
        precondition(caption.chat == nil)
        let message = CaptionChat(
            role: "assistant", message: "격식을 살렸습니다.", proposal: "안녕하세요.", base: "안녕", applied: false)
        caption.chat = [CaptionChat(role: "user", message: "존댓말로 바꿔줘"), message]
        let restored = try JSONDecoder().decode(Caption.self, from: JSONEncoder().encode(caption))
        precondition(restored == caption)
        try ChatEdit.apply(message.id, to: &caption)
        precondition(caption.translation == "안녕하세요." && caption.chat?.last?.applied == true)
        precondition(
            caption.source == "Hello" && caption.timing == "00:00:01,000 --> 00:00:03,000" && caption.note == "검토")
        let exported = try SRT.export([caption]); precondition(exported.contains("안녕하세요."))
        do { try ChatEdit.apply(message.id, to: &caption); fatalError("Double apply") } catch is AppError {}
        var changed = restored; changed.translation = "수동 수정"
        do {
            try ChatEdit.apply(message.id, to: &changed); fatalError("Stale proposal overwrote edit")
        } catch is AppError {}
        precondition(changed.translation == "수동 수정")
        print("PASS: legacy loading, chat persistence, explicit apply, SRT export, stale/double apply protection")
    }
}
