import Foundation

/// An audio stream found in a media file.
struct MediaAudioTrack: Identifiable {
    let id: Int  // Audio ordinal, matching ffmpeg's 0:a:N (not the absolute stream index).
    let label: String
    let isDefault: Bool
}

/// Lists the audio streams in a media file using ffprobe.
enum MediaAudioProbe {
    static func parse(_ data: Data) throws -> [MediaAudioTrack] {
        let root = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let streams = (root?["streams"] as? [[String: Any]] ?? []).filter { $0["codec_type"] as? String == "audio" }
        let languages = [
            "spa": "스페인어", "es": "스페인어", "eng": "영어", "en": "영어", "kor": "한국어", "ko": "한국어", "jpn": "일본어", "ja": "일본어",
            "fra": "프랑스어", "fre": "프랑스어", "deu": "독일어", "ger": "독일어", "zho": "중국어", "chi": "중국어", "ita": "이탈리아어",
            "por": "포르투갈어", "rus": "러시아어",
        ]
        return streams.enumerated().map { i, stream in
            let tags = stream["tags"] as? [String: String] ?? [:]
            let raw = (tags["language"] ?? tags["LANGUAGE"] ?? "und").lowercased()
            let language = languages[raw] ?? (raw == "und" ? "언어 정보 없음" : raw)
            let title = tags["title"] ?? tags["TITLE"] ?? ""
            let channels = stream["channels"] as? Int ?? 0
            let layout = channels == 1 ? "모노" : channels == 2 ? "스테레오" : channels > 0 ? "\(channels)채널" : ""
            let isDefault = (stream["disposition"] as? [String: Int])?["default"] == 1
            let parts = ["\(i+1). " + language, title, layout, isDefault ? "파일 기본값" : ""].filter { !$0.isEmpty }
            return MediaAudioTrack(id: i, label: parts.joined(separator: " · "), isDefault: isDefault)
        }
    }
    static func read(path: String) throws -> [MediaAudioTrack] {
        guard
            let executable = ["/opt/homebrew/bin/ffprobe", "/usr/local/bin/ffprobe"].first(where: {
                FileManager.default.isExecutableFile(atPath: $0)
            })
        else { throw AppError("음성 정보를 읽으려면 ffprobe가 필요해요.") }
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = ["-v", "error", "-show_streams", "-of", "json", path]
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        try process.run()
        let timeout = DispatchWorkItem { if process.isRunning { process.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + 20, execute: timeout)
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        timeout.cancel()
        guard process.terminationStatus == 0 else { throw AppError("음성 정보를 읽지 못했어요. 파일을 확인하고 다시 시도해 주세요.") }
        return try parse(data)
    }
}
