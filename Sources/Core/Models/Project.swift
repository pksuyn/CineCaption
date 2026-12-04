import Foundation
import CryptoKit

/// A single message in the per-caption chat used to request edits.
struct CaptionChat: Codable, Identifiable, Equatable {
    var id = UUID()
    var role: String
    var message: String
    var proposal: String?
    var base: String?
    var applied: Bool?
}

/// One subtitle cue: its number, timing, source text and Korean translation.
struct Caption: Codable, Identifiable, Equatable {
    var id: Int
    var number: String
    var timing: String
    var source: String
    var translation = ""
    var note = ""
    var chat: [CaptionChat]?
    var missingSpeechOrigin: String?
}

/// Filters for the caption list in the review screen.
enum CaptionFilter: String, CaseIterable {
    case all = "전체"
    case review = "검토 필요"
    case lineBreak = "줄바꿈"
    case singleSpeakerLineBreak = "줄바꿈 · 다중 화자 제외"

    func matches(_ caption: Caption) -> Bool {
        switch self {
        case .all: return true
        case .review: return !caption.note.isEmpty || !SRT.warning(caption).isEmpty
        case .lineBreak: return caption.translation.contains("\n")
        case .singleSpeakerLineBreak:
            return caption.translation.contains("\n") && SubtitleLayout.speakerCount(caption.source) < 2
                && SubtitleLayout.speakerCount(caption.translation) < 2
        }
    }
}

/// A subtitle file attached to a project, either the main file or a comparison file.
struct SubtitleAsset: Codable, Identifiable {
    var id: String = UUID().uuidString
    var name: String
    var captions: [Caption]
}

/// Saved progress of the whole-film context analysis, keyed by its inputs.
struct AnalysisCheckpoint: Codable {
    var signature: String
    var notes: [String]
    static func signature(for parts: [String]) -> String {
        let data = (try? JSONEncoder().encode(parts)) ?? Data()
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

/// Everything saved in a CineCaption project file: film details, subtitles, analysis and translations.
struct Project: Codable {
    var analysisCheckpoint: AnalysisCheckpoint?

    var extraSubtitles: [SubtitleAsset]?
    var mediaFile: String?
    var comparisonFiles: [SubtitleAsset] {
        var files = extraSubtitles ?? []
        if let reference, !reference.isEmpty {
            files.insert(SubtitleAsset(id: "reference", name: referenceName ?? "비교 자막", captions: reference), at: 0)
        }
        return files
    }
    var subtitleFiles: [SubtitleAsset] {
        (captions.isEmpty ? [] : [SubtitleAsset(id: "primary", name: sourceName ?? "기본 자막", captions: captions)])
            + comparisonFiles
    }
    mutating func addSubtitle(_ file: SubtitleAsset) {
        if subtitleFiles.contains(where: {
            $0.name == file.name && $0.captions.map(\.source) == file.captions.map(\.source)
                && $0.captions.map(\.timing) == file.captions.map(\.timing)
        }) {
            return
        }
        if captions.isEmpty {
            captions = file.captions
            sourceName = file.name
        } else if reference == nil {
            reference = file.captions
            referenceName = file.name
        } else {
            extraSubtitles = (extraSubtitles ?? []) + [file]
        }
        analysis = ""
        referenceRevision = UUID().uuidString
        automaticReviewDraft = nil
    }
    mutating func removeSubtitle(_ id: String) {
        guard subtitleFiles.contains(where: { $0.id == id }) else { return }
        let remaining = subtitleFiles.filter { $0.id != id }
        captions = remaining.first?.captions ?? []
        sourceName = remaining.first?.name
        reference = remaining.dropFirst().first?.captions
        referenceName = remaining.dropFirst().first?.name
        extraSubtitles = Array(remaining.dropFirst(2))
        analysis = ""
        analysisSettings = ""
        referenceRevision = UUID().uuidString
        automaticReviewDraft = nil
        wholeRevision = nil
        if captions.isEmpty {
            audio = nil
        } else if var audio {
            audio.proposals = AudioSync.proposals(captions, speech: audio.speech)
            audio.applied = false
            self.audio = audio
        }
    }
    mutating func choosePrimary(_ id: String) throws {
        guard id != "primary" else { return }
        let old = SubtitleAsset(name: sourceName ?? "이전 기본 자막", captions: captions)
        if id == "reference", let reference {
            captions = reference
            sourceName = referenceName
            self.reference = old.captions
            referenceName = old.name
        } else if let i = extraSubtitles?.firstIndex(where: { $0.id == id }), let file = extraSubtitles?[i] {
            captions = file.captions
            sourceName = file.name
            extraSubtitles?[i] = old
        } else {
            throw AppError("선택한 자막 파일을 찾을 수 없습니다.")
        }
        analysis = ""
        analysisSettings = ""
        referenceRevision = UUID().uuidString
        automaticReviewDraft = nil
        wholeRevision = nil
        if var audio {
            audio.proposals = AudioSync.proposals(captions, speech: audio.speech)
            audio.applied = false
            self.audio = audio
        }
    }

    var missingSpeechDraft: MissingSpeechDraft?
    var reviewedMissingCandidates: [String]?
    var audio: AudioWorkspace?
    var automaticReviewDraft: ReviewDraft?
    var wholeRevision: WholeRevision?
    var offlineExchange: OfflineExchange?
    var wholeRevisionHistory: [WholeRevision]?
    mutating func clearRevisionRequest(at index: Int) {
        if index == -1 {
            wholeRevision = nil
            offlineExchange = nil
        } else if wholeRevisionHistory?.indices.contains(index) == true {
            wholeRevisionHistory?.remove(at: index)
        }
    }
    mutating func clearAllRevisionWork() {
        wholeRevision = nil
        offlineExchange = nil
        wholeRevisionHistory = nil
    }
    mutating func resumeRevisionRequest(at index: Int) {
        guard let history = wholeRevisionHistory, history.indices.contains(index), !history[index].applied else {
            return
        }
        let selected = history[index]
        wholeRevisionHistory?.remove(at: index)
        offlineExchange = nil
        beginRevision(selected)
    }
    mutating func resetRevisionWork() {
        // Keep the old result in history so resetting the active work is recoverable.
        if let previous = wholeRevision {
            if wholeRevisionHistory == nil { wholeRevisionHistory = [] }
            wholeRevisionHistory?.append(previous)
        }
        wholeRevision = nil
        offlineExchange = nil
    }
    mutating func beginRevision(_ draft: WholeRevision) {
        if var previous = wholeRevision {
            if previous.captionCount == nil { previous.captionCount = captions.count }
            if wholeRevisionHistory == nil { wholeRevisionHistory = [] }
            wholeRevisionHistory?.append(previous)
        }
        wholeRevision = draft
        wholeRevision?.captionCount = captions.count
    }
    var sourceName: String?
    var reference: [Caption]?
    var referenceName: String?
    var referenceRevision: String?
    var name = "새 영화"
    var researchIdentity = ""
    var analysisSettings = ""
    var year = ""
    var research = ""
    var sources: [WebSource] = []
    var background = ""
    var voices = ""
    var analysis = ""
    var captions: [Caption] = []
}

/// A reference link returned by web research.
struct WebSource: Codable, Hashable {
    var title: String
    var url: String
}
