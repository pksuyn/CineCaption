import Foundation

/// Korean line breaking and speaker-dash handling for subtitle display.
enum SubtitleLayout {
    static let guidance =
        " 한국어 자막은 서식 태그 없이 평문으로 반환하라. 문맥에 맞는 합성어 표기와 띄어쓰기를 교정한 후 줄바꿈을 정하라. 줄바꿈은 글자 수의 균형보다 한국어 문장 구조와 의미 단위를 우선한다. 먼저 문장이 끝나는 경계를 고려하고, 다음으로 완성된 주어부·부사어부와 서술부 사이를 고려하라. 관형어와 그 명사구, 소유 표현과 대상, 부사와 그 부사가 꾸미는 서술부, 인명과 호칭·조사, 작품명은 분리하지 마라. 조사 뒤라고 무조건 나누지 말고 앞뒤 어순과 의미 관계를 함께 확인하라. 의존명사·보조용언이 연결된 표현을 유지하라. 호칭 접미사와 조사는 앞말에 붙여라. 실제 줄바꿈으로 의미 경계를 표시하라. 한 자막은 최대 2줄로 반환하라. 두 줄에 담기 어려우면 번역·검토 단계에서 중복 표현을 덜어 자연스럽게 축약하되 의미·부정·인물 관계를 보존하라. 한 줄 23자 안팎을 권장하되 의미 단위를 억지로 끊어 글자 수에 맞추지 마라. 긴 문장은 같은 시간대의 의미와 감정을 보존하며 간결하게 번역하라. 원문의 두 화자가 한 칸에 있으면 각 화자를 '- '로 시작하는 별도 줄로 구분하고 순서를 유지하라. 근거 없이 화자 이름이나 변경을 추측하지 마라. 중요한 정보·부정·호칭은 삭제하지 마라."

    static func visibleCount(_ text: String) -> Int {
        text.replacingOccurrences(of: "<[^>]*>", with: "", options: .regularExpression).count
    }
    static func speakerCount(_ text: String) -> Int {
        let plain = text.replacingOccurrences(of: "<[^>]*>", with: "", options: .regularExpression)
        let lines = plain.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter {
            !$0.isEmpty
        }
        let marked = lines.map { $0.range(of: "^[-–—]\\s*\\S", options: .regularExpression) != nil }
        let count = marked.filter { $0 }.count
        // Some SRTs mark only the second speaker; the initial unmarked line is still dialogue.
        return count > 0 && marked.first == false ? count + 1 : count
    }
    static func phraseUnits(_ words: [String]) -> [String] {
        func plain(_ s: String) -> String {
            s.replacingOccurrences(of: "<[^>]*>", with: "", options: .regularExpression)
        }
        var units: [String] = []
        // Quoted titles are indivisible, including an unfinished title at a cue boundary.
        let closing: [Character: Character] = ["(": ")", "『": "』", "「": "」", "《": "》", "〈": "〉", "“": "”", "‘": "’"]
        var grouped: [String] = []
        var stack: [Character] = []
        for word in words {
            if !stack.isEmpty && !grouped.isEmpty {
                grouped[grouped.count - 1] += " " + word
            } else {
                grouped.append(word)
            }
            for ch in plain(word) {
                if let end = closing[ch] { stack.append(end) } else if stack.last == ch { stack.removeLast() }
            }
        }
        for word in grouped {
            let current = plain(word)
            let previous = units.last.map(plain) ?? ""
            let explainedNoun =
                current.contains("(") && previous.range(of: "[가-힣]+(은|운|한|된|적)$", options: .regularExpression) != nil
            let dependent =
                current.range(of: "^(거|것|수|줄|때|데|뿐|듯|만큼)([가-힣]*)([.,!?…]*)$", options: .regularExpression) != nil
            let modifier =
                previous.range(of: "[가-힣]*(을|를|는|은|던|할|갈|볼|될|올|줄|한|간|본|된|온|인)$", options: .regularExpression) != nil
            let auxiliary =
                previous.range(of: "(게|지|고|수|것|거)$", options: .regularExpression) != nil
                && current.range(of: "^(하|해|했|할|있|없|않|못|돼|되|된|될)[가-힣]*[.,!?…]*$", options: .regularExpression) != nil
            if !units.isEmpty && ((dependent && modifier) || auxiliary || explainedNoun) {
                units[units.count - 1] += " " + word
            } else {
                units.append(word)
            }
        }
        return units
    }
    static func boundaryCost(_ left: String) -> Int {
        if visibleCount(left) < 7 { return 15 }
        let last = left.split(separator: " ").last.map(String.init) ?? left
        if ["이미", "아직", "다시", "함께", "직접", "매우", "너무", "정말", "더", "잘", "못", "안", "꼭", "곧", "계속", "바로"].contains(last) {
            return 40
        }
        if ["귀하의", "당신의", "우리의", "나의", "그의", "그녀의", "제", "내", "네"].contains(last) { return 40 }
        if left.range(of: "[,;:!?。.!…]$", options: .regularExpression) != nil { return -30 }
        if left.range(of: "[가-힣](에서|에게|한테|께서|으로|로|까지|부터|보다|처럼|와|과|의|은|는|이|가|을|를|에|도|만)$", options: .regularExpression)
            != nil
        {
            return -16
        }
        return 0
    }
    static func format(_ text: String, limit: Int = 23) -> String {
        let text = KoreanPunctuation.clean(text).replacingOccurrences(
            of: "(?<=[가-힣])\\s+님(?=[은는이가을를께도만의\\s.!?…]|$)", with: "님", options: .regularExpression
        ).replacingOccurrences(
            of: "</?(?:i|b|u|font|span)(?:\\s[^>]*)?>", with: "", options: [.regularExpression, .caseInsensitive]
        ).replacingOccurrences(of: "(?<=[가-힣])[『「《〈]", with: " $0", options: .regularExpression)
        guard limit > 0 else { return text }
        // Tags remain indivisible; only whitespace boundaries become line breaks.
        let regex = try! NSRegularExpression(pattern: "<[^>]*>|[^\\s<]+|<")
        let originalLines = text.components(separatedBy: "\n")
        let special =
            text.contains("\n\n") || text.contains("♪") || text.contains("♫") || text.contains("[")
            || text.contains("<br")
        // Ordinary single-speaker line breaks are soft. Reflow them as one utterance.
        // Keep explicit speaker and lyric/annotation boundaries intact.
        let lines = speakerCount(text) == 0 && !special ? [originalLines.joined(separator: " ")] : originalLines
        return lines.flatMap { line -> [String] in
            if visibleCount(line) <= limit { return [line] }
            let ns = line as NSString
            let matches = regex.matches(in: line, range: NSRange(location: 0, length: ns.length))
            var words: [String] = []
            var previousEnd = 0
            for m in matches {
                let token = ns.substring(with: m.range)
                let gap = ns.substring(with: NSRange(location: previousEnd, length: m.range.location - previousEnd))
                if !words.isEmpty && gap.isEmpty { words[words.count - 1] += token } else { words.append(token) }
                previousEnd = NSMaxRange(m.range)
            }
            words = phraseUnits(words)
            // Prefer two complete sentences when both fit a modest reading allowance.
            // Formatting never deletes dialogue to satisfy a visual length target.
            if words.count > 1 {
                let sentences = (1..<words.count).filter {
                    words[$0 - 1].range(of: "[.!?…]$", options: .regularExpression) != nil
                }.map { i in
                    (words[..<i].joined(separator: " "), words[i...].joined(separator: " "))
                }.filter {
                    visibleCount($0.0) >= 7 && visibleCount($0.1) >= 7 && visibleCount($0.0) <= limit + 10
                        && visibleCount($0.1) <= limit + 10
                }
                if let split = sentences.min(by: {
                    abs(visibleCount($0.0) - visibleCount($0.1)) < abs(visibleCount($1.0) - visibleCount($1.1))
                }) {
                    return [split.0, split.1]
                }
            }
            // Balance only at phrase boundaries, never inside a linked Korean expression.
            if words.count > 1 {
                let candidates = (1..<words.count).map { i -> (String, String) in
                    (words[..<i].joined(separator: " "), words[i...].joined(separator: " "))
                }.filter {
                    visibleCount($0.0) <= limit && visibleCount($0.1) <= limit && !["-", "–", "—"].contains($0.0)
                }
                if let best = candidates.min(by: {
                    abs(visibleCount($0.0) - visibleCount($0.1)) + boundaryCost($0.0) < abs(
                        visibleCount($1.0) - visibleCount($1.1)) + boundaryCost($1.0)
                }) {
                    return [best.0, best.1]
                }
            }
            // If two standard-length lines cannot fit, retain every word in two lines.
            // Reading-length warnings and AI revision handle shortening separately.
            if words.count > 1 {
                let candidates = (1..<words.count).filter {
                    !["-", "–", "—"].contains(words[..<$0].joined(separator: " "))
                }.map { i in
                    (words[..<i].joined(separator: " "), words[i...].joined(separator: " "))
                }
                func cost(_ pair: (String, String)) -> Int {
                    let a = visibleCount(pair.0), b = visibleCount(pair.1)
                    return max(0, a - limit) * 4 + max(0, b - limit) * 4 + abs(a - b) + boundaryCost(pair.0)
                }
                if let best = candidates.min(by: { cost($0) < cost($1) }) { return [best.0, best.1] }
            }
            return [line]

        }.joined(separator: "\n")
    }
}

/// Rules that keep each translation tied to the timing of its own cue.
enum CueAlignment {
    static let guidance =
        " 시간대별 대사 대응을 최우선으로 지켜라. 기준 자막은 출력 ID와 시간 경계의 기준이며 의미의 절대 기준이 아니다. 각 ID의 한국어에는 여러 자막과 음성 인식 자료를 대조하여 그 시간대의 동일 대사로 확인한 내용만 담아라. 주변 대사는 화자·문맥 파악용이지 번역 내용을 가져오는 대상이 아니다. 여러 칸에 걸친 문장을 통째로 번역한 뒤 글자 수로 재분배하지 마라. 한국어 어순을 자연스럽게 만들기 위해 다음 칸의 핵심 내용·부정·답변·이름을 앞당기거나 현재 칸의 내용을 다음 칸으로 미루지 마라. 완결된 문장보다 같은 시점의 의미 대응을 우선하며 문장 조각·연결형 어미를 허용한다. 비교 자막의 구간 나눔이 달라도 기준 자막 경계를 유지한다. 괄호 설명 때문에 해당 칸의 원문 의미를 다른 칸으로 밀어내지 말고 설명을 줄여라. 기존 번역이 다른 칸의 내용을 포함하면 해당 시간대의 자료를 교차 확인한 의미로 다시 작성한다. 음성을 듣지 않았으므로 음성과 정확히 맞는다고 단정하거나 시간 수정을 제안하지 마라."
    static let repairRequest =
        "전체 대사 대응 점검: 모든 ID의 기준 원문과 현재 한국어를 각 시간대별로 대조해줘. 각 시간대의 번역에 원문 의미의 누락·추가·중복이나 앞뒤 칸으로의 내용 이동이 있는지 점검해줘. 문단 전체를 다시 나눠 담지 말고, 각 칸의 원문 의미가 그 칸의 한국어에만 나오도록 잘못 배분된 번역을 수정해줘. 문장 조각도 허용하고 기존 말투·용어는 가능한 유지해줘. 올바른 칸은 그대로 두고, 수정 이유에 어떤 의미가 어긋났는지 적어줘. 판단하기 어려우면 불확실하다고 적고 내용을 지어내지 마. 시간값은 바꾸지 마."
    static func input(_ captions: [Caption]) -> String {
        captions.map {
            "대상 ID: \($0.id)\n이 칸의 고정 시간: \($0.timing)\n시간 기준 자막 원문: \($0.source)\n현재 한국어: \($0.translation)"
        }.joined(separator: "\n---\n")
    }
}

/// Removes Spanish opening punctuation that has no Korean equivalent.
enum KoreanPunctuation {
    static func clean(_ text: String) -> String {
        text.replacingOccurrences(of: "¡", with: "").replacingOccurrences(of: "¿", with: "")
    }
}
