import Foundation
@main struct MaterialsTests {
    static func main() throws {
        func file(_ name: String, _ source: String) -> SubtitleAsset {
            SubtitleAsset(
                name: name,
                captions: [Caption(id: 0, number: "1", timing: "00:00:01,000 --> 00:00:02,000", source: source)])
        }
        var p = Project(); p.name = "My movie"; p.year = "2026"; p.voices = "Soft"
        let es = file("es.srt", "Hola"), en = file("en.srt", "Hello"), fr = file("fr.srt", "Bonjour")
        p.addSubtitle(es); p.captions[0].translation = "안녕"; p.addSubtitle(en); p.addSubtitle(fr)
        precondition(p.subtitleFiles.count == 3 && p.comparisonFiles.count == 2)
        precondition(p.name == "My movie" && p.year == "2026" && p.voices == "Soft")
        p.addSubtitle(fr); precondition(p.subtitleFiles.count == 3)
        p.analysis = "old"; try p.choosePrimary(fr.id)
        precondition(p.sourceName == "fr.srt" && p.captions[0].source == "Bonjour" && p.analysis.isEmpty)
        let old = p.comparisonFiles.first { $0.name == "es.srt" }!
        precondition(old.captions[0].translation == "안녕")
        try p.choosePrimary(old.id); precondition(p.captions[0].translation == "안녕")
        try p.choosePrimary("reference"); precondition(p.sourceName == "en.srt" && p.subtitleFiles.count == 3)
        p.mediaFile = "/tmp/movie.mkv"
        let loaded = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(p))
        precondition(loaded.comparisonFiles.count == 2 && loaded.mediaFile == p.mediaFile)
        var raw = try JSONSerialization.jsonObject(with: JSONEncoder().encode(p)) as! [String: Any]
        raw.removeValue(forKey: "extraSubtitles"); raw.removeValue(forKey: "mediaFile")
        let legacy = try JSONDecoder().decode(Project.self, from: JSONSerialization.data(withJSONObject: raw))
        precondition(legacy.comparisonFiles.count == 1)
        print(
            "PASS: multiple SRT, duplicate import, default switch preserves prior translation, metadata, media persistence, legacy loading"
        )
    }
}
