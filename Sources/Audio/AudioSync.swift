import Foundation

/// A recognized word or phrase with its start and end time.
struct SpeechSpan: Codable {
    var text: String
    var start: Double
    var end: Double
}

/// Settings and detected languages for a speech recognition run.
struct SpeechRecognitionInfo: Codable {
    var model: String
    var requestedLanguage: String
    var detectedLanguages: [String]
    var task: String
    var settingsVersion: String
    var audioTrack: Int
}

/// Speech recognition output for one media file.
struct SpeechDocument: Codable {
    var name: String
    var segments: [SpeechSpan]
    var words: [SpeechSpan]
    var recognition: SpeechRecognitionInfo? = nil
}

/// A suggested timing change for one caption, based on recognized speech.
struct TimingProposal: Codable, Identifiable {
    var id: Int
    var source: String
    var before: String
    var after: String
}

/// Speech recognition results and timing proposals stored in a project.
struct AudioWorkspace: Codable {
    var speech: SpeechDocument
    var proposals: [TimingProposal] = []
    var applied: Bool = false
}

/// Matches recognized speech to existing captions and proposes timing changes.
enum AudioSync {
    static func stamp(_ seconds: Double) -> String {
        let n = max(0, Int((seconds * 1000).rounded()))
        return String(format: "%02d:%02d:%02d,%03d", n / 3600000, n / 60000 % 60, n / 1000 % 60, n % 1000)
    }
    static func timing(_ start: Double, _ end: Double) -> String { "\(stamp(start)) --> \(stamp(end))" }
    static func valid(_ s: SpeechSpan) -> Bool {
        s.start.isFinite && s.end.isFinite && s.start >= 0 && s.end > s.start
            && !s.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    static func captions(_ speech: SpeechDocument) throws -> [Caption] {
        guard !speech.segments.isEmpty, speech.segments.allSatisfy(valid), speech.words.allSatisfy(valid) else {
            throw AppError("음성 인식 결과의 시간 또는 대사가 올바르지 않습니다.")
        }
        return speech.segments.enumerated().map {
            Caption(
                id: $0.offset, number: String($0.offset + 1), timing: timing($0.element.start, $0.element.end),
                source: $0.element.text, note: "음성 인식 원문 · 이름·화자·인식 오류 검토 필요")
        }
    }
    static func tokens(_ text: String) -> [String] {
        text.replacingOccurrences(of: "<[^>]*>", with: "", options: .regularExpression).folding(
            options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX")
        ).components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
    }
    // Conservative matching: require a unique, exact multiword phrase near the existing cue.
    // Short replies and translated reference text are not reliable timing anchors.
    static func proposals(_ captions: [Caption], speech: SpeechDocument) -> [TimingProposal] {
        let words = speech.words.filter(valid).flatMap { word in
            tokens(word.text).map { SpeechSpan(text: $0, start: word.start, end: word.end) }
        }
        var result: [TimingProposal] = []
        for cue in captions {
            let needle = tokens(cue.source)
            guard needle.count >= 3 else { continue }
            let times = cue.timing.components(separatedBy: " --> ")
            guard times.count == 2 else { continue }
            let oldStart = SRT.seconds(times[0]), oldEnd = SRT.seconds(times[1])
            let nearby = words.filter { $0.start >= oldStart - 30 && $0.end <= oldEnd + 30 }
            guard nearby.count >= needle.count else { continue }
            let hits = (0...(nearby.count - needle.count)).filter { index in
                Array(nearby[index..<index + needle.count].map(\.text)) == needle
            }
            guard hits.count == 1, let first = hits.first else { continue }
            let start = nearby[first].start, end = nearby[first + needle.count - 1].end
            guard end - start <= max(12, oldEnd - oldStart + 5) else { continue }
            let changed = timing(start, end)
            if changed != cue.timing {
                result.append(TimingProposal(id: cue.id, source: cue.source, before: cue.timing, after: changed))
            }
        }
        // Reject proposals crossing either updated or unchanged neighboring cues.
        var accepted = result
        while true {
            let map = Dictionary(uniqueKeysWithValues: accepted.map { ($0.id, $0.after) })
            let filtered = accepted.filter { p in
                guard let i = captions.firstIndex(where: { $0.id == p.id }) else { return false }
                let t = p.after.components(separatedBy: " --> ")
                if i > 0 {
                    let prev = (map[captions[i - 1].id] ?? captions[i - 1].timing).components(separatedBy: " --> ")
                    if SRT.seconds(prev[1]) > SRT.seconds(t[0]) { return false }
                }
                if i + 1 < captions.count {
                    let next = (map[captions[i + 1].id] ?? captions[i + 1].timing).components(separatedBy: " --> ")
                    if SRT.seconds(t[1]) > SRT.seconds(next[0]) { return false }
                }
                return true
            }
            if filtered.count == accepted.count { return filtered }
            accepted = filtered
        }
    }
    static func apply(_ proposals: [TimingProposal], to captions: inout [Caption], undo: Bool = false) throws {
        guard Set(proposals.map(\.id)).count == proposals.count,
            proposals.allSatisfy({ p in
                captions.contains { $0.id == p.id && $0.source == p.source && $0.timing == (undo ? p.after : p.before) }
            })
        else { throw AppError("자막이 수정되어 시간 제안이 오래됐습니다. 다시 대조해 주세요.") }
        for p in proposals {
            if let i = captions.firstIndex(where: { $0.id == p.id }) { captions[i].timing = undo ? p.before : p.after }
        }
    }
}
