import Foundation

/// Detects sentences that mix polite and casual Korean speech levels.
enum KoreanRegister {
    static let guidance =
        " 한 화자가 같은 상대에게 하는 한 문장 안에서는 상대 호칭·2인칭 대명사·자기 지칭·종결어미를 함께 맞춰라. '네가 아버지께 제 얘기 한 적 있어요?'처럼 너/네가와 제/해요체를 섞지 마라. 존댓말이라면 불필요한 2인칭을 생략하고 '아버지께 제 얘기 한 적 있어요?', 반말이라면 '아버지한테 내 얘기 한 적 있어?'처럼 관계에 맞춰 통일하라. 단순히 끝에 요를 붙이지 마라. 누구의 아버지인지, 말한 사람과 들은 사람, 질문·명령의 방향을 바꾸지 마라. 아버지께·드리다처럼 제3자를 높이는 표현은 상대에게 쓰는 존댓말과 구별한다. 따옴표 안 인용이나 다른 화자의 대사는 각각 따로 판정하라. 높임말을 맞추기 위해 너를 당신으로 일괄 치환하거나 실제 갈등을 순화하지 마라."
    static func issue(_ text: String) -> String? {
        var plain = KoreanPunctuation.clean(text).replacingOccurrences(
            of: "<[^>]*>", with: "", options: .regularExpression)
        // Quoted speech can intentionally use a different register. Do not compare it to the narrator.
        for pattern in [#"“[^”]*”"#, #"‘[^’]*’"#, #"\"[^\"]*\""#, #"'[^']*'"#] {
            plain = plain.replacingOccurrences(of: pattern, with: " ", options: .regularExpression)
        }
        // Soft line wrapping is not a speaker change; explicit dialogue dashes are.
        plain = plain.replacingOccurrences(of: #"(?m)^\s*[-–—]\s*"#, with: "|", options: .regularExpression)
        for sentence in plain.components(separatedBy: CharacterSet(charactersIn: "|.!?。！？")) {
            let line = sentence.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(
                in: .whitespacesAndNewlines)
            let informalYou =
                line.range(of: #"(?:^|\s)(?:너|네가|네게|너는|너를|너한테|너에게|너의|너랑|너도|너만)(?=\s|$)"#, options: .regularExpression)
                != nil
            let politeEnd = line.range(of: #"(?:요|습니다|습니까|십시오|입니다|입니까)\s*$"#, options: .regularExpression) != nil
            // Indirect reported clauses need context, not a deterministic rejection.
            let reported = line.range(of: #"(?:다고|라고|냐고|자고)\s"#, options: .regularExpression) != nil
            if informalYou && politeEnd && !reported {
                return "반말 호칭과 존댓말 어미 혼용: 같은 화자의 너·네가와 해요체를 관계에 맞춰 통일하세요. 인칭·행동 주체는 유지하세요."
            }
            let humbleSelf =
                line.range(of: #"(?:^|\s)(?:제가|저는|저를|저한테|저에게|제)(?=\s|$)"#, options: .regularExpression) != nil
            let casualEnd =
                line.range(of: #"(?:했어|그랬어|있어|없어|할게|해줄게|줄게|할까|했니|하니)\s*$"#, options: .regularExpression) != nil
            if humbleSelf && casualEnd && !reported {
                return "낮춘 자기 지칭과 반말 어미 혼용: 제·제가와 반말 종결을 화자·상대 관계에 맞춰 함께 교정하세요."
            }
        }
        return nil
    }
}

/// Keeps each character's speech level and forms of address consistent.
enum VoiceConsistency {
    static let guidance =
        KoreanRegister.guidance
        + " 인물 관계에 따른 말투를 일관되게 유지하라. 화자→상대별로 기본 높임말·호칭·친밀도와 근거를 번역 지침에 정리하고, 같은 관계에서는 장면이나 요청 묶음이 바뀌어도 유지하라. 외국어의 친칭/반말형을 한국어의 무례한 반말로 기계적으로 대응시키지 마라. 부모·자식의 친밀한 대화에서는 따뜻한 가족 말투를 사용하고 원문 근거 없이 '야', '너', 거친 명령조나 비아냥을 추가하지 마라. 관계와 장면에서 확인된 공손함·친밀도에 맞는 말투를 유지하고, 특정 성별·나이·가족 역할만으로 높임말을 일률적으로 정하지 마라. 원문에 실제 갈등·모욕·반항이 있으면 그 감정은 지우지 마라. 화자와 상대가 불확실하면 가족관계나 존댓말 규칙을 추측해 확정하지 말고 note에 표시하라. 사용자 지정 말투를 우선하며 기존 번역은 일관성 참고일 뿐 명백한 오역·무례함을 그대로 답습하지 마라. 어미 전환은 상대 변경·관계 변화·감정 변화의 근거가 있을 때만 허용한다."
    static let repairRequest =
        "전체 자막의 존댓말·반말, 호칭과 자기 지칭을 화자→상대별로 점검해줘. 원문과 앞뒤 대사, 작품에서 확인된 관계·친밀도·시대 배경, 사용자가 정한 말투를 근거로 일관되게 다듬어줘. 같은 문장 안의 호칭·대명사·높임 표현·종결어미도 함께 맞춰줘. 외국어의 친근한 표현을 무례한 한국어로 옮기거나, 원문에 없는 거친 호칭·명령조를 추가하지 마. 실제 갈등·유머·감정과 의도적인 말투 변화는 보존해줘. 특정 인물·가족관계·장면을 가정하지 말고, 화자와 상대를 확인할 근거가 부족하면 검토 메모에 남겨줘. 시간과 대사별 의미를 유지하고, 올바른 번역은 그대로 두며 수정한 이유를 적어줘."
    static func previous(_ captions: [Caption], before id: Int) -> String {
        let end = max(0, min(id, captions.count))
        return CueAlignment.input(Array(captions[max(0, end - 20)..<end].filter { !$0.translation.isEmpty }))
    }
}

/// Punctuation rules for Korean output.
enum KoreanLocalization {
    static let guidance =
        " 한국어 번역에 스페인어의 여는 문장부호 ¡·¿를 남기지 말고 한국어 문장부호를 사용하라. 한국어에 직접 대응하지 않거나 한국 관객에게 낯선 관용구·문화·역사·제도·단위 표현은 맥락과 감정, 시대상에 맞는 쉬운 한국어로 의역하라. 단순 음역과 부자연스러운 직역을 피하되 외국 배경을 한국 제도로 바꾸지 마라. 의역만으로 의미 전달이 부족하고 이해에 꼭 필요한 경우, 해당 표현 바로 뒤에 짧고 쉬운 괄호 설명을 붙여라. 예: 시에스타(낮잠 휴식). 설명은 관객이 보는 번역 text에 포함하고 note에만 숨기지 마라. 쉽게 이해되는 표현에는 설명을 붙이지 마라. 반복 용어는 앞선 번역을 확인해 첫 등장에만 설명하되 독립적으로 이해가 필요한 경우에만 반복하라. 뜻이 불확실하면 설명을 지어내지 말고 note에 검토 필요를 기록하라. 장황한 해설, 원문에 없는 사건·의도·결말, 복선의 정답을 추가하지 마라. 읽기 시간을 고려해 의역을 우선하고 설명은 최소화하라."
}
