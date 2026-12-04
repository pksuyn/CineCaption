import Foundation
@main struct MissingSpeechTests {
    static func main() throws {
        let old = Caption(id: 0, number: "1", timing: AudioSync.timing(2, 4), source: "Hola", translation: "안녕")
        let speech = SpeechDocument(
            name: "test", segments: [],
            words: [
                SpeechSpan(text: "Hello", start: 0.2, end: 0.8), SpeechSpan(text: "there", start: 0.9, end: 1.5),
                SpeechSpan(text: "Hola", start: 2.2, end: 3), SpeechSpan(text: "Goodbye", start: 5, end: 6),
            ])
        let candidates = MissingSpeech.candidates([old], speech: speech)
        precondition(candidates.count == 2 && candidates[0].source == "Hello there")
        var p = Project(); p.captions = [old]; p.analysis = "old analysis"; p.analysisSettings = "old settings"
        var translated = candidates; translated[0].translation = "안녕하세요"; translated[1].translation = "잘 가요"
        p.missingSpeechDraft = MissingSpeechDraft(
            request: "test", baseline: [old], candidates: translated, selected: [0, 1])
        try MissingSpeech.apply(to: &p)
        precondition(p.analysis.isEmpty && p.analysisSettings.isEmpty)
        precondition(
            p.captions.count == 3 && p.captions[1].translation == old.translation && p.captions[1].timing == old.timing)
        precondition(p.captions.map(\.id) == [0, 1, 2])
        precondition(MissingSpeech.candidates(p.captions, speech: speech).isEmpty)
        do { try MissingSpeech.apply(to: &p); preconditionFailure("duplicate apply") } catch {}
        var partial = Project(); partial.captions = [old]
        var mixed = candidates; mixed[0].translation = "안녕하세요"; mixed[1].note = "재시도 필요 · 응답 오류"
        partial.missingSpeechDraft = MissingSpeechDraft(
            request: "test", baseline: [old], candidates: mixed, selected: [0, 1])
        try MissingSpeech.applyTranslated(to: &partial)
        precondition(partial.captions.count == 2 && partial.captions.contains { $0.translation == old.translation })
        precondition(partial.missingSpeechDraft?.candidates.count == 1 && partial.missingSpeechDraft?.selected == [0])
        precondition(partial.missingSpeechDraft?.candidates[0].note.hasPrefix("재시도 필요") == true)
        try MissingSpeech.applyTranslated(to: &partial)
        precondition(partial.captions.count == 2)
        var prepared = Project(); prepared.captions = [old]; prepared.analysis = "stale analysis"
        prepared.missingSpeechDraft = MissingSpeechDraft(
            request: "prepare", baseline: [old], candidates: translated, selected: [0, 1])
        try MissingSpeech.prepareSources(to: &prepared)
        precondition(prepared.captions.count == 3 && prepared.analysis.isEmpty)
        precondition(prepared.captions[0].source == candidates[0].source && prepared.captions[0].translation.isEmpty)
        precondition(prepared.captions[1].translation == old.translation && prepared.captions[1].timing == old.timing)
        try MissingSpeech.prepareSources(to: &prepared)
        precondition(prepared.captions.count == 3)
        var sourcePartial = Project(); sourcePartial.captions = [old]
        sourcePartial.missingSpeechDraft = MissingSpeechDraft(
            request: "prepare", baseline: [old], candidates: candidates, selected: [0])
        try MissingSpeech.prepareSources(to: &sourcePartial)
        precondition(sourcePartial.captions.count == 2)
        precondition(sourcePartial.missingSpeechDraft?.applied == false)
        precondition(sourcePartial.missingSpeechDraft?.candidates.count == 1)
        precondition(sourcePartial.missingSpeechDraft?.selected.isEmpty == true)
        sourcePartial.missingSpeechDraft?.selected = [0]
        try MissingSpeech.prepareSources(to: &sourcePartial)
        precondition(sourcePartial.captions.count == 3)
        // Provenance survives save/reopen, editing, and changed timings.
        var undo = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(prepared))
        undo.captions[0].note = "edited note"
        undo.captions[0].timing = AudioSync.timing(0.1, 1.6)
        undo.captions[1].translation = "기존 자막 수정 유지"
        undo.missingSpeechDraft = nil
        precondition(MissingSpeech.addedIDs(undo).count == 2)
        try MissingSpeech.undoSources(to: &undo)
        precondition(undo.captions.count == 1 && undo.captions[0].translation == "기존 자막 수정 유지")
        precondition(undo.captions[0].timing == old.timing && undo.captions[0].id == 0)
        precondition(undo.missingSpeechDraft?.candidates.count == 2)
        do { try MissingSpeech.undoSources(to: &undo); preconditionFailure("double undo") } catch {}
        undo.missingSpeechDraft?.selected = [0, 1]
        try MissingSpeech.prepareSources(to: &undo)
        precondition(undo.captions.count == 3)
        var legacy = prepared
        for i in legacy.captions.indices { legacy.captions[i].missingSpeechOrigin = nil }
        legacy.missingSpeechDraft = nil
        try MissingSpeech.undoSources(to: &legacy)
        precondition(legacy.captions == [old])
        var stale = Project(); stale.captions = [old];
        stale.missingSpeechDraft = MissingSpeechDraft(
            request: "test", baseline: [old], candidates: translated, selected: [0]);
        stale.captions[0].translation = "안녕하세요"
        do { try MissingSpeech.apply(to: &stale); preconditionFailure("stale") } catch {}
        precondition(stale.captions.count == 1)
        var blank = Project(); blank.captions = [old];
        blank.missingSpeechDraft = MissingSpeechDraft(
            request: "test", baseline: [old], candidates: candidates, selected: [0])
        do { try MissingSpeech.apply(to: &blank); preconditionFailure("blank") } catch {}
        precondition(blank.captions == [old])
        let decoded = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(p));
        precondition(decoded.missingSpeechDraft?.applied == true)
        precondition(MissingSpeech.requested("등장인물이 영어로 말하면, 자막이 안나오는데 그 부분은 음성 인식 자료를 바탕으로 한글 자막을 생성해줘."))
        precondition(!VoiceConsistency.repairRequest.contains("식당") && !VoiceConsistency.repairRequest.contains("엄마"))
        print("Missing speech tests passed")
    }
}
