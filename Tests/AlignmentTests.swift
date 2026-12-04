import Foundation
@main struct AlignmentTests {
    static func main() throws {
        let raw =
            "7\n00:01:01,010 --> 00:01:02,230\nIf you\n\n8\n00:01:02,800 --> 00:01:04,500\ncome back,\n\n9\n00:01:05,000 --> 00:01:07,999\nI will leave.\n"
        var cues = try SRT.parse(raw)
        for (i, t) in ["네가", "돌아오면", "난 떠날 거야"].enumerated() { cues[i].translation = t }
        let packet = CueAlignment.input(cues)
        for c in cues {
            precondition(
                packet.contains(
                    "대상 ID: \(c.id)\n이 칸의 고정 시간: \(c.timing)\n시간 기준 자막 원문: \(c.source)\n현재 한국어: \(c.translation)"))
        }
        let output = try SRT.parse(SRT.export(cues))
        precondition(output.map(\.number) == cues.map(\.number))
        precondition(output.map(\.timing) == cues.map(\.timing))
        precondition(output.map(\.source) == cues.map(\.translation))
        print(
            "PASS: per-cue source/time/translation binding; irregular intermediate times, gaps and numbering preserved on export"
        )
    }
}
