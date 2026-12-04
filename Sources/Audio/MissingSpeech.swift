import Foundation

// Keep additions separate from edits: existing cue IDs must not be re-used until application.

/// Captions proposed for speech that has no subtitle yet.
struct MissingSpeechDraft: Codable {
    var excluded: [Caption]? = nil
    var request: String
    var baseline: [Caption]
    var candidates: [Caption]
    var selected: [Int] = []
    var applied = false
}

/// Finds recognized speech with no matching subtitle and proposes new captions.
enum MissingSpeech {
    // A trusted Korean baseline is context only; only reviewed gap candidates are writable.
    static let supplementGuidance =
        " 기존 한국어 번역은 변경하지 않는 편집 기준이며 의미의 절대 정답은 아니다. 비교 자료와 충돌하는 기준 번역의 사실·관계는 답습하지 말고 note에 검토 필요를 남겨라. 주변 기준 번역의 인명·용어·화자별 높임말을 따르되 기존 칸은 절대로 수정하거나 다시 번역하지 마라. 지정된 누락 후보만 번역하라. 여러 자막으로 나뉜 문장은 앞뒤 문맥으로 이해하고 다른 칸의 내용을 중복 추가하지 마라. 인명과 행동 주체·대상·전달 관계를 생략하지 마라. 별개 발화를 임의로 인용문으로 묶지 마라. hermano/brother만으로 형·동생을 추측하지 마라. 근거가 부족한 화자·관계·고유명사는 note에 검토 필요를 기록하라. 반복 잡음이나 불명확한 음성을 그럴듯한 대사로 만들지 말고 '(알아들을 수 없는 소리)' 같은 대체 자막을 생성하지 마라."
    static func unusable(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.contains("알아들을 수 없는 소리") { return true }
        let plain = trimmed.replacingOccurrences(of: "[^\\p{L}\\p{N}]", with: "", options: .regularExpression)
        guard plain.count >= 40,
            let repeated = plain.range(of: "(.{1,8})\\1{5,}", options: .regularExpression)
        else { return false }
        return Double(plain[repeated].count) / Double(plain.count) > 0.85
    }
    static func reviewNote(_ cue: Caption, baseline: [Caption]) -> String {
        let t = range(cue)
        var notes = ["누락 후보 · 영상에서 실제 발화와 중복 여부를 확인한 뒤 선택하세요"]
        if t.1 - t.0 < 0.5 { notes.append("짧은 발화 · 단독 자막보다 앞뒤 문장에 포함됐는지 확인") }
        if baseline.contains(where: {
            let r = range($0)
            return overlaps((r.0 - 0.5, r.1 + 0.5), t)
        }) {
            notes.append("기준 자막 경계 근처 · 타이밍 차이일 수 있음")
        }
        let normalized = cue.source.lowercased().filter { $0.isLetter || $0.isNumber }
        if !normalized.isEmpty
            && baseline.contains(where: {
                let r = range($0)
                return r.1 > t.0 - 5 && r.0 < t.1 + 5
                    && [$0.source, $0.translation].contains {
                        $0.lowercased().filter { $0.isLetter || $0.isNumber }.contains(normalized)
                    }
            })
        {
            notes.append("주변 자막과 표현 중복 가능")
        }
        return notes.joined(separator: " · ")
    }
    static func context(for cue: Caption, baseline: [Caption]) -> [Caption] {
        let t = range(cue)
        return baseline.sorted {
            abs(range($0).0 - t.0) < abs(range($1).0 - t.0)
        }.prefix(6).sorted { range($0).0 < range($1).0 }
    }
    static func requested(_ text: String) -> Bool {
        let text = text.replacingOccurrences(of: " ", with: "")
        return ["누락", "빠진", "안나오", "없는구간", "없는대사"].contains(where: text.contains)
            && ["음성", "대사", "자막"].contains(where: text.contains)
    }
    static func range(_ c: Caption) -> (Double, Double) {
        let t = c.timing.components(separatedBy: " --> ")
        guard t.count == 2 else { return (-1, -1) }
        return (SRT.seconds(t[0]), SRT.seconds(t[1]))
    }
    static func overlaps(_ a: (Double, Double), _ b: (Double, Double)) -> Bool { a.0 < b.1 && b.0 < a.1 }
    static func candidates(
        _ captions: [Caption], speech: SpeechDocument, includeReview: Bool = true, includeNoise: Bool = false
    ) -> [Caption] {
        let occupied = captions.map(range)
        let margin = includeReview ? 0.0 : 0.12
        // Compare at the same millisecond precision as SRT. Do not cut or extend speech.
        func rounded(_ t: Double) -> Double { (t * 1000).rounded() / 1000 }
        // Word timestamps let us find missing phrases even inside a long ASR segment.
        // Never clip a word against a subtitle boundary or estimate timestamps from text length.
        let spans = (speech.words.isEmpty ? speech.segments : speech.words).filter(AudioSync.valid).sorted {
            $0.start < $1.start
        }
        var groups: [[SpeechSpan]] = [], group: [SpeechSpan] = []
        func flush() {
            if !group.isEmpty {
                groups.append(group)
                group = []
            }
        }
        for raw in spans {
            let span = SpeechSpan(text: raw.text, start: rounded(raw.start), end: rounded(raw.end))
            guard span.end > span.start else { continue }
            if occupied.contains(where: { overlaps(($0.0 - margin, $0.1 + margin), (span.start, span.end)) }) {
                flush()
                continue
            }
            if let last = group.last, span.start - last.end > 0.8 || span.end - group[0].start > 5.0 { flush() }
            // Chunk overlaps in ASR output can repeat words. Keep only disjoint timing groups.
            if let last = group.last, span.start < last.end { continue }
            group.append(span)
        }
        flush()
        var result: [Caption] = []
        for group in groups {
            guard let first = group.first, let last = group.last,
                last.end - first.start >= (includeReview ? 0.001 : 0.25)
            else { continue }
            let interval = (first.start, last.end)
            guard !occupied.contains(where: { overlaps($0, interval) }),
                !result.contains(where: { overlaps(range($0), interval) })
            else { continue }
            let source = group.map(\.text).joined(separator: " ")
            guard includeNoise || !unusable(source) else { continue }
            var cue = Caption(
                id: result.count, number: String(result.count + 1), timing: AudioSync.timing(first.start, last.end),
                source: source)
            cue.note = unusable(source) ? "반복 잡음 의심 · 원시 인식은 보존하며 자동 번역·추가에서 제외" : reviewNote(cue, baseline: captions)
            result.append(cue)
        }
        return result
    }
    static func addedIDs(_ project: Project) -> Set<Int> {
        let draft = project.missingSpeechDraft
        return Set(
            project.captions.filter { cue in
                if cue.missingSpeechOrigin != nil || cue.note.contains("음성 인식 추가안") { return true }
                guard let draft, draft.applied else { return false }
                return draft.candidates.contains {
                    draft.selected.contains($0.id) && $0.source == cue.source && $0.timing == cue.timing
                }
                    && !draft.baseline.contains { $0.source == cue.source && $0.timing == cue.timing }
            }.map(\.id))
    }
    static func undoSources(to project: inout Project) throws {
        let ids = addedIDs(project)
        guard !ids.isEmpty else { throw AppError("되돌릴 누락 대사가 없어요.") }
        let removed = project.captions.filter { ids.contains($0.id) }
        var kept = project.captions.filter { !ids.contains($0.id) }
        for i in kept.indices {
            kept[i].id = i
            kept[i].number = String(i + 1)
        }
        project.captions = kept
        project.analysis = ""
        project.analysisSettings = ""
        project.wholeRevision = nil
        project.automaticReviewDraft = nil
        project.reviewedMissingCandidates = nil
        var candidates = project.audio.map { Self.candidates(kept, speech: $0.speech) } ?? removed
        for i in candidates.indices {
            candidates[i].id = i
            candidates[i].number = String(i + 1)
        }
        project.missingSpeechDraft = MissingSpeechDraft(request: "누락 원문 준비", baseline: kept, candidates: candidates)
        if var audio = project.audio {
            audio.proposals = AudioSync.proposals(kept, speech: audio.speech)
            audio.applied = false
            project.audio = audio
        }
    }
    // Prepare ASR additions as source material; translation happens after shared analysis.
    static func prepareSources(to project: inout Project) throws {
        guard let original = project.missingSpeechDraft, !original.applied else { return }
        var copy = project
        for i in copy.missingSpeechDraft!.candidates.indices {
            copy.missingSpeechDraft!.candidates[i].translation = ""
            copy.missingSpeechDraft!.candidates[i].note = "음성 인식 추가안 · 원문 자료로 추가됨"
        }
        try apply(to: &copy, requireTranslation: false)
        var remaining = original.candidates.filter { !original.selected.contains($0.id) }
        for i in remaining.indices {
            remaining[i].id = i
            remaining[i].number = String(i + 1)
        }
        if !remaining.isEmpty {
            copy.missingSpeechDraft = MissingSpeechDraft(
                request: original.request, baseline: copy.captions, candidates: remaining)
        }
        copy.reviewedMissingCandidates = remaining.map { $0.timing + $0.source }
        project = copy
    }
    static func applyTranslated(to project: inout Project) throws {
        guard let original = project.missingSpeechDraft, !original.applied else { return }
        let ready = original.candidates.filter { original.selected.contains($0.id) && !$0.translation.isEmpty }.map(
            \.id)
        guard !ready.isEmpty else { return }
        var copy = project
        copy.missingSpeechDraft?.selected = ready
        try apply(to: &copy)
        // Keep reviewed translation guidance for subsequent gap-only requests.
        copy.analysis = project.analysis
        var remaining = original.candidates.filter { !ready.contains($0.id) }
        let selectedKeys = Set(
            original.candidates.filter { original.selected.contains($0.id) }.map { $0.timing + $0.source })
        for i in remaining.indices {
            remaining[i].id = i
            remaining[i].number = String(i + 1)
        }
        if !remaining.isEmpty {
            var next = MissingSpeechDraft(request: original.request, baseline: copy.captions, candidates: remaining)
            next.selected = remaining.filter { selectedKeys.contains($0.timing + $0.source) }.map(\.id)
            copy.missingSpeechDraft = next
        }
        project = copy
    }
    static func apply(to project: inout Project, requireTranslation: Bool = true) throws {
        guard var draft = project.missingSpeechDraft, !draft.applied, project.captions == draft.baseline else {
            throw AppError("자막이 달라졌어요. 누락 대사를 다시 찾아 주세요.")
        }
        let chosen = draft.candidates.filter { draft.selected.contains($0.id) }
        guard !chosen.isEmpty else { throw AppError("추가할 대사를 선택해 주세요.") }
        var combined = project.captions
        for cue in chosen {
            let t = range(cue)
            guard t.0 >= 0, t.1 > t.0,
                (!requireTranslation || !cue.translation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty),
                !unusable(cue.source), (!requireTranslation || !unusable(cue.translation)),
                !combined.contains(where: { overlaps(range($0), t) })
            else { throw AppError("번역이 비어 있거나 기존 자막과 시간이 겹쳐요. 아무 내용도 추가하지 않았어요.") }
            if let issue = KoreanRegister.issue(cue.translation) { throw AppError(issue) }
            var added = cue
            added.missingSpeechOrigin = UUID().uuidString
            combined.append(added)
        }
        combined.sort { range($0).0 < range($1).0 }
        for i in combined.indices {
            combined[i].id = i
            combined[i].number = String(i + 1)
        }
        project.captions = combined
        project.analysis = ""
        project.analysisSettings = ""
        // Invalidate index-based proposals after inserting new cues.
        project.wholeRevision = nil
        project.automaticReviewDraft = nil
        if var audio = project.audio {
            audio.proposals = AudioSync.proposals(combined, speech: audio.speech)
            audio.applied = false
            project.audio = audio
        }
        draft.applied = true
        project.missingSpeechDraft = draft
    }
}
