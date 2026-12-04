import Foundation
@main struct MediaTrackTests {
    static func main() throws {
        let json =
            #"{"streams":[{"index":0,"codec_type":"video"},{"index":2,"codec_type":"audio","tags":{"language":"spa","title":"Original"},"channels":2,"disposition":{"default":1}},{"index":5,"codec_type":"audio","tags":{"language":"eng","title":"Commentary"},"channels":6},{"index":6,"codec_type":"subtitle"},{"index":9,"codec_type":"audio"}]}"#
        let tracks = try MediaAudioProbe.parse(Data(json.utf8))
        assert(tracks.map(\.id) == [0, 1, 2])
        assert(tracks[0].label.contains("스페인어") && tracks[0].label.contains("스테레오") && tracks[0].isDefault)
        assert(tracks[1].label.contains("Commentary") && tracks[1].label.contains("6채널"))
        assert(tracks[2].label.contains("언어 정보 없음"))
        let empty = try MediaAudioProbe.parse(Data(#"{"streams":[{"codec_type":"video"}]}"#.utf8));
        assert(empty.isEmpty)
        var project = Project()
        let a = Caption(id: 0, number: "1", timing: "00:00:01,000 --> 00:00:02,000", source: "A", translation: "가")
        let b = Caption(id: 0, number: "1", timing: "00:00:01,000 --> 00:00:02,000", source: "B", translation: "나")
        project.addSubtitle(SubtitleAsset(name: "a.srt", captions: [a]));
        project.addSubtitle(SubtitleAsset(name: "b.srt", captions: [b]))
        project.removeSubtitle("primary");
        assert(
            project.sourceName == "b.srt" && project.captions[0].translation == "나" && project.comparisonFiles.isEmpty)
        project.removeSubtitle("primary"); assert(project.captions.isEmpty && project.sourceName == nil)
        print(
            "PASS: attachment removal and promotion; audio ordinal mapping, language/title/channel labels, default and missing metadata"
        )
    }
}
