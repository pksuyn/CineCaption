import Foundation
@main struct Tests {
    static func main() throws {
        let words = [
            SpeechSpan(text: "Hello", start: 2, end: 2.3), SpeechSpan(text: "my", start: 2.4, end: 2.6),
            SpeechSpan(text: "friend!", start: 2.7, end: 3),
        ]
        let speech = SpeechDocument(
            name: "test.wav", segments: [SpeechSpan(text: "Hello my friend!", start: 2, end: 3)], words: words)
        var c = [Caption(id: 0, number: "1", timing: "00:00:01,000 --> 00:00:02,000", source: "Hello my friend!")]
        let p = AudioSync.proposals(c, speech: speech); assert(p.count == 1)
        try AudioSync.apply(p, to: &c); assert(c[0].timing == "00:00:02,000 --> 00:00:03,000")
        try AudioSync.apply(p, to: &c, undo: true); assert(c[0].timing == p[0].before)
        c[0].source = "Goodbye"; do { try AudioSync.apply(p, to: &c); assert(false) } catch {}
        assert(AudioSync.proposals(c, speech: speech).isEmpty)
        c[0].source = "Hello my friend!"
        let repeated = SpeechDocument(
            name: "r", segments: speech.segments,
            words: words + words.map { SpeechSpan(text: $0.text, start: $0.start + 5, end: $0.end + 5) })
        assert(AudioSync.proposals(c, speech: repeated).isEmpty)
        c.append(Caption(id: 1, number: "2", timing: "00:00:02,500 --> 00:00:04,000", source: "Other"))
        assert(AudioSync.proposals(c, speech: speech).isEmpty)
        let generated = try AudioSync.captions(speech); assert(generated.count == 1)
        let bad = SpeechDocument(name: "bad", segments: [SpeechSpan(text: "x", start: 2, end: 1)], words: [])
        do { _ = try AudioSync.captions(bad); assert(false) } catch {}
        var project = Project(); project.audio = AudioWorkspace(speech: speech, proposals: p)
        let restored = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(project))
        assert(restored.audio?.proposals.count == 1)
        let badSlash = #"{"items":[{"id":0,"text":"우리가 탈영하면 죽을 거라고\n/ 믿게 하려고 하지만,","note":""}]}"#
        do { _ = try APIClient.validate(badSlash, ids: [0]); assert(false) } catch {}
        print("Audio matching, ambiguity, overlap, undo, stale and malformed tests passed")
    }
}
