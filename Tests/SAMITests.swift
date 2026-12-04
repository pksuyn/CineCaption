import Foundation
import CoreFoundation
@main struct SAMITests {
    static func main() throws {
        let text =
            "<SAMI><BODY><SYNC Start=1000><P Class=KRCC>안녕<br>세상 &amp; &#33;<P Class=ENCC>Hello<SYNC Start='2500'><P Class=KRCC>&nbsp;<P Class=ENCC>&nbsp;</BODY></SAMI>"
        let files = try SAMI.parse(text, name: "test.smi")
        precondition(files.count == 2)
        let ko = files.first { $0.name.contains("krcc") }!.captions
        precondition(ko.count == 1 && ko[0].source == "안녕\n세상 & !")
        precondition(ko[0].timing == "00:00:01,000 --> 00:00:02,500")
        let final = try SAMI.parse("<sync start=0><p>last", name: "a.smi")[0].captions[0]
        precondition(final.timing.hasSuffix("00:00:03,000") && !final.note.isEmpty)
        do { _ = try SAMI.parse("<sync start=200><p>a<sync start=100><p>b", name: "a"); preconditionFailure() } catch {}
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".smi")
        defer { try? FileManager.default.removeItem(at: url) }
        let encoding = String.Encoding(
            rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.dosKorean.rawValue)))
        try text.data(using: encoding)!.write(to: url)
        let decoded = try SubtitleImport.read(url)
        precondition(decoded.count == 2)
        print("PASS: SMI streams, clear cue, line breaks, entities, end fallback, invalid timing, Korean encoding")
    }
}
