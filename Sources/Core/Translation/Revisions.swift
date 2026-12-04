import Foundation

/// Film-wide edit requests: resuming, validating and applying proposed changes.
enum WholeEdit {
    static func shouldResume(_ draft: WholeRevision?, request: String) -> Bool {
        guard let draft, !draft.applied else { return false }
        return draft.request == request.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func apply(to project: inout Project) throws {
        guard var draft = project.wholeRevision, !draft.applied, !draft.items.isEmpty else {
            throw AppError("적용할 전체 수정안이 없습니다.")
        }
        guard Set(draft.items.map(\.id)).count == draft.items.count else { throw AppError("중복 수정안이 있습니다. 다시 생성하세요.") }
        for item in draft.items {
            guard project.captions.indices.contains(item.id) else { throw AppError("대사 구성이 달라졌습니다.") }
            if let issue = KoreanRegister.issue(item.after) { throw AppError("수정안 말투 확인 필요: " + issue) }
            let c = project.captions[item.id]
            guard c.source == item.source, c.timing == item.timing, c.translation == item.before else {
                throw AppError("수정안 생성 후 대사가 변경됐습니다. 전체 수정안을 새로 생성하세요. 아무 내용도 적용하지 않았습니다.")
            }
            guard !item.after.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !item.after.contains("\n\n")
            else { throw AppError("유효하지 않은 수정안이 있습니다.") }
        }
        // Proposals were formatted at generation time. Preserve the reviewed text
        // exactly, including manual line breaks in unchanged translations.
        for item in draft.changedItems {
            project.captions[item.id].translation = item.after
        }
        draft.applied = true
        project.wholeRevision = draft
    }
}

/// Applies a change suggested in a caption's chat.
enum ChatEdit {
    static func apply(_ messageID: UUID, to caption: inout Caption) throws {
        guard let index = caption.chat?.firstIndex(where: { $0.id == messageID }),
            let message = caption.chat?[index], message.role == "assistant",
            let proposal = message.proposal, !proposal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            message.applied != true
        else { throw AppError("적용할 수정안이 없습니다.") }
        guard caption.translation == message.base else { throw AppError("수정안 생성 후 번역이 변경됐습니다. 현재 번역을 기준으로 다시 요청하세요.") }
        guard !proposal.contains("\n\n") else { throw AppError("수정안에 빈 줄이 있습니다. 다시 요청하세요.") }
        if let issue = KoreanRegister.issue(proposal) { throw AppError("수정안 말투 확인 필요: " + issue) }
        caption.translation = SubtitleLayout.format(proposal)
        caption.chat?[index].applied = true
    }
}
