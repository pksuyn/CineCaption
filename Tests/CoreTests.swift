import Foundation
@main struct CoreTests {
    static func main() throws {
        let input =
            "\u{FEFF}7\r\n00:00:01,000 --> 00:00:03,200\r\n<i>Hello.</i>\r\nFriend.\r\n \r\n9\r\n00:00:03,200 --> 00:00:05,000\r\nGoodbye.\r\n"
        var parsed = try SRT.parse(input)
        precondition(parsed.count == 2 && parsed[0].id == 0 && parsed[1].number == "9")
        precondition(parsed[0].source == "<i>Hello.</i>\nFriend.")
        expectFailure { _ = try SRT.export(parsed) }
        parsed[0].translation = "<i>안녕.</i>\n친구야."
        parsed[1].translation = "잘 가."
        let roundtrip = try SRT.parse(SRT.export(parsed))
        precondition(roundtrip.map(\.timing) == parsed.map(\.timing))
        precondition(roundtrip[0].source == parsed[0].translation)  // Export preserves the confirmed text and manual line breaks.
        expectFailure { _ = try SRT.parse("1\n00:00:04,000 --> 00:00:02,000\nHi") }
        expectFailure { _ = try SRT.parse("1\n00:70:04,000 --> 00:80:02,000\nHi") }
        expectFailure { _ = try SRT.parse("") }
        let json = "{\"items\":[{\"id\":0,\"text\":\"안녕\",\"note\":\"\"},{\"id\":1,\"text\":\"잘 가\",\"note\":\"\"}]}"
        precondition(tryValid(json, [0, 1]))
        expectFailure { _ = try APIClient.validate(json, ids: [0, 2]) }
        expectFailure { _ = try APIClient.validate(json, ids: [0]) }
        expectFailure { _ = try APIClient.validate(json.replacingOccurrences(of: "안녕", with: ""), ids: [0, 1]) }
        var p = Project(); p.sourceName = "original.es.srt"; p.captions = parsed;
        p.sources = [WebSource(title: "Source", url: "https://example.com")]
        let restored = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(p))
        precondition(
            restored.captions == parsed && restored.sources == p.sources && restored.sourceName == "original.es.srt")
        var old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(p)) as! [String: Any]
        old.removeValue(forKey: "sourceName")
        let migrated = try JSONDecoder().decode(Project.self, from: JSONSerialization.data(withJSONObject: old))
        precondition(migrated.sourceName == nil && migrated.captions == parsed)
        print(
            "PASS: SRT encoding/newlines, multiline tags, timestamps, export completeness, invalid SRT, response ID validation, empty translations, project roundtrip"
        )
    }
    static func tryValid(_ text: String, _ ids: [Int]) -> Bool { (try? APIClient.validate(text, ids: ids)) != nil }
    static func expectFailure(_ action: () throws -> Void) {
        do { try action(); fatalError("Expected rejection") } catch {}
    }
}
