import Foundation
@main struct TranslationEvidenceTests {
    static func main() throws {
        func cue(_ id: Int, _ start: Double, _ text: String) -> Caption {
            Caption(
                id: id, number: String(id + 1), timing: AudioSync.timing(start, start + 1), source: text,
                translation: "기존 번역\n보존")
        }
        var p = Project(); p.captions = [cue(0, 10, "target-a"), cue(1, 30, "target-b")]
        p.referenceName = "Spanish.srt";
        p.reference = [cue(0, 10, "No eres qué"), cue(1, 20, "unrelated-gap"), cue(2, 30, "Tu vida")]
        p.extraSubtitles = [SubtitleAsset(id: "en", name: "English.srt", captions: [cue(0, 10, "You're not what")])]
        p.audio = AudioWorkspace(
            speech: SpeechDocument(
                name: "saved-ASR",
                segments: [
                    SpeechSpan(text: "ASR here", start: 10, end: 11),
                    SpeechSpan(text: "ASR unrelated", start: 20, end: 21),
                ], words: []))
        let legacyData = try JSONEncoder().encode(p.audio!.speech)
        let legacy = try JSONDecoder().decode(SpeechDocument.self, from: legacyData)
        precondition(legacy.recognition == nil)
        precondition(TranslationEvidence.context(p, captions: p.captions).contains("인식 이력 없음"))
        p.audio?.speech.recognition = SpeechRecognitionInfo(
            model: "test-model", requestedLanguage: "es", detectedLanguages: ["es", "en"], task: "transcribe",
            settingsVersion: "v2", audioTrack: 0)
        let newSpeech = try JSONDecoder().decode(SpeechDocument.self, from: JSONEncoder().encode(p.audio!.speech))
        precondition(
            newSpeech.recognition?.task == "transcribe" && newSpeech.recognition?.detectedLanguages == ["es", "en"])
        let provenance = TranslationEvidence.context(p, captions: p.captions)
        precondition(
            provenance.contains("test-model") && provenance.contains("동일 모델") && provenance.contains("음성 트랙 1"))
        let before = p.captions
        let context = TranslationEvidence.context(p, captions: p.captions.reversed())
        for value in [
            "Spanish.srt", "English.srt", "No eres qué", "Tu vida", "You're not what", "saved-ASR", "ASR here", "원음 확인",
        ] { precondition(context.contains(value), value) }
        precondition(!context.contains("unrelated"))
        let ticket = try OfflineExchange.prepare(project: &p, request: "오류 검토", batchSize: 0)
        precondition(ticket.prompt.contains("Spanish.srt") && ticket.prompt.contains("saved-ASR"))
        precondition(p.captions == before)
        p.offlineExchange?.qualityContext = nil
        let refreshed = try OfflineExchange.prepare(project: &p, request: "오류 검토", batchSize: 0)
        precondition(refreshed.token == ticket.token && refreshed.prompt.contains("Spanish.srt"))
        precondition(p.captions == before)
        let restored = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(p))
        precondition(restored.offlineExchange?.qualityContext == refreshed.qualityContext)
        precondition(
            restored.offlineExchange?.captions == ticket.captions && restored.offlineExchange?.token == ticket.token)
        let old = OfflineExchange(request: "이전 형식", captions: before)
        var object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as! [String: Any]
        object.removeValue(forKey: "qualityContext")
        let decoded = try JSONDecoder().decode(
            OfflineExchange.self, from: JSONSerialization.data(withJSONObject: object))
        precondition(decoded.qualityContext == nil && decoded.prompt.contains("이전 형식"))
        p.reference = [cue(0, 10, String(repeating: "long", count: 5000)), cue(1, 10, "after-limit")]
        let limited = TranslationEvidence.context(p, captions: before)
        precondition(limited.contains("이후 항목 생략") && !limited.contains("after-limit"))
        precondition(limited.contains("English.srt") && limited.contains("saved-ASR"))
        print(
            "PASS: original/ASR evidence in exported request, unsorted sparse selection, exact captions preserved, bounded truncation per source, persisted and legacy tickets"
        )
    }
}
