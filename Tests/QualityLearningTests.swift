import Foundation
@main struct QualityLearningTests {
    static func main() throws {
        var p = Project()
        p.captions = [
            Caption(id: 0, number: "1", timing: "00:00:01,000 --> 00:00:02,000", source: "Listen.", translation: "들어봐.")
        ]
        let item = RevisionItem(
            id: 0, source: "Listen.", timing: p.captions[0].timing, before: "적어놨어.", after: "들어봐.", reason: "독립 발화")
        p.wholeRevision = WholeRevision(request: "의미 수정", items: [item])
        precondition(TranslationQuality.examples(p).isEmpty)
        p.wholeRevision?.applied = true
        precondition(TranslationQuality.examples(p).contains("들어봐."))
        let saved = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(p))
        precondition(TranslationQuality.examples(saved) == TranslationQuality.examples(p))
        p.captions[0].translation = "잘 들어."
        precondition(TranslationQuality.examples(p).isEmpty)
        precondition(TranslationQuality.examples(Project()).isEmpty)
        p.captions[0].translation = "들어봐."
        let ticket = try OfflineExchange.prepare(project: &p, request: "검토")
        precondition(ticket.prompt.contains(TranslationQuality.guidance))
        precondition(ticket.prompt.contains("현재 영화에서 사용자가 적용한 수정 사례"))
        let oldData = Data("{\"token\":\"old\",\"request\":\"검토\",\"captions\":[]}".utf8)
        let old = try JSONDecoder().decode(OfflineExchange.self, from: oldData)
        precondition(old.qualityContext == nil)
        var cue = p.captions[0]; cue.translation = ""
        precondition(SRT.warning(cue) == "미번역 대사")
        cue.translation = "깨진 � 글자"; precondition(SRT.warning(cue) == "깨진 문자 확인")
        cue.translation = "안녕."; precondition(TranslationQuality.warning(cue) == nil)
        print(
            "PASS: applied-only examples, stale exclusion, project isolation, persistence, offline guidance, old-file compatibility and quality flags"
        )
    }
}
