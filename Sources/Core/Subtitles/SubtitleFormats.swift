import Foundation

/// Parsing and writing of SubRip (.srt) subtitles.
enum SRT {
    static func parse(_ text: String) throws -> [Caption] {
        let clean = text.replacingOccurrences(of: "\u{FEFF}", with: "").replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        // Split on blank lines, including whitespace-only lines.
        let normalized = clean.replacingOccurrences(of: "\n[ \t]*\n+", with: "\n\n", options: .regularExpression)
        var captions: [Caption] = []
        for block in normalized.components(separatedBy: "\n\n") {
            let lines = block.components(separatedBy: "\n")
            guard lines.count >= 3, Int(lines[0].trimmingCharacters(in: .whitespaces)) != nil else {
                throw AppError("\(captions.count + 1)번째 자막의 번호 또는 내용이 올바르지 않습니다.")
            }
            let timing = lines[1]
            let pattern = "^\\d{2,}:[0-5]\\d:[0-5]\\d,\\d{3} --> \\d{2,}:[0-5]\\d:[0-5]\\d,\\d{3}(?: .*)?$"
            guard timing.range(of: pattern, options: .regularExpression) != nil else {
                throw AppError("\(lines[0])번 자막의 시간 형식을 확인해 주세요.")
            }
            let times = timing.components(separatedBy: " --> ")
            guard seconds(times[1]) > seconds(times[0]) else {
                throw AppError("\(lines[0])번 자막의 종료 시간이 시작 시간보다 빠르거나 같습니다.")
            }
            captions.append(
                Caption(
                    id: captions.count, number: lines[0], timing: timing,
                    source: lines.dropFirst(2).joined(separator: "\n")))
        }
        guard !captions.isEmpty else { throw AppError("자막이 비어 있습니다.") }
        return captions
    }
    static func seconds(_ text: String) -> Double {
        let fields = text.prefix(while: { $0 != " " }).split(whereSeparator: { $0 == ":" || $0 == "," }).map {
            Double($0) ?? 0
        }
        guard fields.count == 4 else { return 0 }
        return fields[0] * 3600 + fields[1] * 60 + fields[2] + fields[3] / 1000
    }
    static func export(_ captions: [Caption]) throws -> String {
        guard !captions.isEmpty,
            captions.allSatisfy({ !$0.translation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
        else { throw AppError("번역하지 않은 자막이 있습니다. 번역을 완료하거나 작업 파일로 저장해 주세요.") }
        return captions.map {
            "\($0.number)\n\($0.timing)\n\($0.translation.trimmingCharacters(in: .whitespacesAndNewlines))"
        }.joined(separator: "\n\n") + "\n"
    }
    static func warning(_ c: Caption) -> String {
        if let issue = TranslationQuality.warning(c) { return issue }
        if let issue = KoreanRegister.issue(c.translation) { return issue }
        let lines = c.translation.components(separatedBy: "\n")
        if c.translation.contains("\n\n") { return "빈 줄을 제거해 주세요" }
        if SubtitleLayout.speakerCount(c.source) >= 2
            && SubtitleLayout.speakerCount(c.translation) != SubtitleLayout.speakerCount(c.source)
        {
            return "원문 화자 구분 확인 필요"
        }
        if lines.count > 2
            || lines.contains(where: {
                $0.replacingOccurrences(of: "<[^>]*>", with: "", options: .regularExpression).count > 23
            })
        {
            return "자막 길이 검토"
        }
        let times = c.timing.components(separatedBy: " --> ")
        if times.count == 2 && Double(c.translation.count) / max(0.1, seconds(times[1]) - seconds(times[0])) > 15 {
            return "읽는 속도 검토"
        }
        return ""
    }
}

/// Reading of SAMI (.smi) subtitles.
enum SAMI {
    private static func matches(_ pattern: String, _ text: String) -> [NSTextCheckingResult] {
        (try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]))?.matches(
            in: text, range: NSRange(text.startIndex..., in: text)) ?? []
    }
    private static func part(_ text: String, _ range: NSRange) -> String {
        guard let r = Range(range, in: text) else { return "" }
        return String(text[r])
    }
    private static func plain(_ html: String) -> String {
        var value = html.replacingOccurrences(of: "[\\r\\n\\t]+", with: " ", options: .regularExpression)
        value = value.replacingOccurrences(of: "(?i)<br\\s*/?>", with: "\n", options: .regularExpression)
        value = value.replacingOccurrences(of: "<[^>]*>", with: "", options: .regularExpression)
        for m in matches("&#(x[0-9a-f]+|[0-9]+);", value).reversed() {
            let number = part(value, m.range(at: 1))
            let hex = number.lowercased().hasPrefix("x")
            if let code = UInt32(hex ? String(number.dropFirst()) : number, radix: hex ? 16 : 10),
                let scalar = UnicodeScalar(code), let r = Range(m.range, in: value)
            {
                value.replaceSubrange(r, with: String(scalar))
            }
        }
        for (entity, replacement) in [
            ("&nbsp;", " "), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&apos;", "'"), ("&amp;", "&"),
        ] { value = value.replacingOccurrences(of: entity, with: replacement, options: .caseInsensitive) }
        return value.split(separator: "\n", omittingEmptySubsequences: false).map {
            $0.replacingOccurrences(of: "[ ]+", with: " ", options: .regularExpression).trimmingCharacters(
                in: .whitespaces)
        }.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
    private static func stamp(_ ms: Int) -> String {
        String(format: "%02d:%02d:%02d,%03d", ms / 3600000, (ms / 60000) % 60, (ms / 1000) % 60, ms % 1000)
    }
    static func parse(_ input: String, name: String) throws -> [SubtitleAsset] {
        let text = input.replacingOccurrences(of: "<!--.*?-->", with: "", options: .regularExpression)
        let syncs = matches("<sync\\b[^>]*\\bstart\\s*=\\s*[\"']?([0-9]+)[\"']?[^>]*>", text)
        guard !syncs.isEmpty else { throw AppError("SMI 파일에서 자막 시간을 찾지 못했어요.") }
        var streams: [String: [(Int, String)]] = [:]
        var order: [String] = []
        var previous = -1
        for (i, sync) in syncs.enumerated() {
            guard let start = Int(part(text, sync.range(at: 1))), start > previous, start < Int.max - 5000 else {
                throw AppError("SMI 자막 시간이 순서대로 되어 있지 않아요.")
            }
            previous = start
            let begin = NSMaxRange(sync.range)
            let end = i + 1 < syncs.count ? syncs[i + 1].range.location : (text as NSString).length
            let body = part(text, NSRange(location: begin, length: end - begin))
            let paragraphs = matches("<p\\b([^>]*)>", body)
            var entries: [String: String] = [:]
            if paragraphs.isEmpty { entries[""] = plain(body) }
            for (j, p) in paragraphs.enumerated() {
                let attrs = part(body, p.range(at: 1))
                let cls =
                    matches("\\bclass\\s*=\\s*[\"']?([^\\s\"'>]+)", attrs).first.map {
                        part(attrs, $0.range(at: 1)).lowercased()
                    } ?? ""
                let b = NSMaxRange(p.range)
                let e = j + 1 < paragraphs.count ? paragraphs[j + 1].range.location : (body as NSString).length
                let line = plain(part(body, NSRange(location: b, length: e - b)))
                entries[cls] = [entries[cls], line].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n")
            }
            for cls in entries.keys.sorted() {
                if streams[cls] == nil { order.append(cls) }
                streams[cls, default: []].append((start, entries[cls] ?? ""))
            }
        }
        var files: [SubtitleAsset] = []
        for cls in order {
            let events = streams[cls] ?? []
            var captions: [Caption] = []
            for (i, event) in events.enumerated() where !event.1.isEmpty {
                let guessed = i + 1 == events.count
                let end = guessed ? event.0 + 3000 : events[i + 1].0
                var cue = Caption(
                    id: captions.count, number: String(captions.count + 1),
                    timing: stamp(event.0) + " --> " + stamp(end), source: event.1)
                if guessed { cue.note = "SMI 마지막 종료 시간이 없어 3초로 설정했어요. 영상과 확인해 주세요." }
                captions.append(cue)
            }
            if !captions.isEmpty {
                files.append(
                    SubtitleAsset(
                        name: name + (order.count > 1 ? " · " + (cls.isEmpty ? "기본" : cls) : ""), captions: captions))
            }
        }
        guard !files.isEmpty else { throw AppError("SMI 파일에 읽을 수 있는 대사가 없어요.") }
        return files
    }
}

// SAMI uses millisecond SYNC starts and separate P classes for language streams.
// https://learn.microsoft.com/en-us/previous-versions/windows/desktop/dnacc/understanding-sami-1.0

/// Reads subtitle files in any supported format and text encoding.
enum SubtitleImport {
    static func read(_ url: URL) throws -> [SubtitleAsset] {
        let data = try Data(contentsOf: url)
        var text: String?
        if data.starts(with: [0xff, 0xfe]) || data.starts(with: [0xfe, 0xff]) {
            text = String(data: data, encoding: .utf16)
        } else {
            text = String(data: data, encoding: .utf8)
        }
        if text == nil {
            let korean = String.Encoding(
                rawValue: CFStringConvertEncodingToNSStringEncoding(
                    CFStringEncoding(CFStringEncodings.dosKorean.rawValue)))
            text = String(data: data, encoding: korean)
        }
        guard let text else { throw AppError("자막 인코딩을 읽지 못했어요. UTF-8로 저장한 뒤 다시 추가해 주세요.") }
        if ["smi", "sami"].contains(url.pathExtension.lowercased()) {
            return try SAMI.parse(text, name: url.lastPathComponent)
        }
        return [SubtitleAsset(name: url.lastPathComponent, captions: try SRT.parse(text))]
    }
}
