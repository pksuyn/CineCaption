import Foundation
@main struct SupplementQualityTests {
    static func main() throws {
        let original = Caption(
            id: 0, number: "1", timing: AudioSync.timing(10, 12), source: "Pedro will give you a letter.",
            translation: "페드로가 편지를\n전해줄 거야.", note: "확정", chat: [CaptionChat(role: "user", message: "이름 유지")])
        precondition(MissingSpeech.unusable(String(repeating: "WH", count: 50)))
        precondition(MissingSpeech.unusable("(알아들을 수 없는 소리)"))
        precondition(!MissingSpeech.unusable("¡Viva! ¡Viva!"))
        let speech = SpeechDocument(
            name: "quality", segments: [],
            words: [
                SpeechSpan(text: "covered", start: 10.1, end: 10.8),
                SpeechSpan(text: "boundary", start: 12.05, end: 12.4),
                SpeechSpan(text: String(repeating: "WH", count: 50), start: 15, end: 16.4),
                SpeechSpan(text: "Gracias", start: 20, end: 21),
            ])
        let relaxed = MissingSpeech.candidates([original], speech: speech)
        precondition(relaxed.count == 2 && relaxed.contains { $0.source == "boundary" })
        precondition(MissingSpeech.candidates([original], speech: speech, includeNoise: true).count == 3)
        var found = MissingSpeech.candidates([original], speech: speech, includeReview: false)
        precondition(found.count == 1 && found[0].source == "Gracias")
        precondition(MissingSpeech.context(for: found[0], baseline: [original]) == [original])
        found[0].translation = "고마워."
        var p = Project(); p.captions = [original]; p.analysis = "페드로 표기와 반말 유지"
        p.missingSpeechDraft = MissingSpeechDraft(
            request: "누락만", baseline: p.captions, candidates: found, selected: [0])
        try MissingSpeech.applyTranslated(to: &p)
        precondition(p.captions[0] == original && p.captions.count == 2)
        precondition(p.analysis == "페드로 표기와 반말 유지")
        precondition(MissingSpeech.candidates(p.captions, speech: speech, includeReview: false).isEmpty)
        let reopened = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(p))
        precondition(reopened.captions == p.captions)
        var bad = Project(); bad.captions = [original]; found[0].translation = "(알아들을 수 없는 소리)"
        bad.missingSpeechDraft = MissingSpeechDraft(
            request: "누락만", baseline: bad.captions, candidates: found, selected: [0])
        do { try MissingSpeech.applyTranslated(to: &bad); preconditionFailure("noise accepted") } catch {}
        precondition(bad.captions == [original])
        if CommandLine.arguments.count == 3 {
            let base = try SRT.parse(String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8)).map {
                c -> Caption in
                var c = c; c.translation = c.source; return c
            }
            struct Recovery: Decodable { var project: Project }
            let rec = try JSONDecoder().decode(
                Recovery.self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[2])))
            let candidates = MissingSpeech.candidates(base, speech: rec.project.audio!.speech)
            var test = Project(); test.captions = base
            var translated = candidates
            // Exercise a real insertion even when this completed baseline has no eligible gaps.
            if translated.isEmpty {
                translated = [
                    Caption(
                        id: 0, number: "1", timing: AudioSync.timing(1, 2),
                        source: "Synthetic gap for preservation test")
                ]
            }
            for i in translated.indices { translated[i].translation = "검토한 누락 테스트 대사" }
            if !translated.isEmpty {
                test.missingSpeechDraft = MissingSpeechDraft(
                    request: "보존 검증", baseline: base, candidates: translated, selected: translated.map(\.id))
                try MissingSpeech.applyTranslated(to: &test)
                let retained = test.captions.filter { $0.missingSpeechOrigin == nil }
                precondition(retained.count == base.count)
                for (old, new) in zip(base, retained) {
                    precondition(
                        old.translation == new.translation && old.source == new.source && old.timing == new.timing
                            && old.note == new.note && old.chat == new.chat)
                }
            }
            print("PASS: actual baseline", base.count, "preserved; raw speech gap candidates", candidates.count)
        }
        print(
            "PASS: noise rejection, boundary protection, context, exact baseline preservation, reload and no duplicate insertion"
        )
    }
}
