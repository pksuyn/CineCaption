import Foundation
@main struct VoiceTests {
    static func main() throws {
        let captions = (0..<35).map {
            Caption(
                id: $0, number: String($0 + 1), timing: "00:00:01,000 --> 00:00:02,000", source: "source-\($0)",
                translation: "말투-\($0)")
        }
        let context = VoiceConsistency.previous(captions, before: 30)
        for id in 10..<30 { precondition(context.contains("말투-\(id)")) }
        precondition(!context.contains("말투-30") && !context.contains("말투-9\n"))
        precondition(VoiceConsistency.previous(captions, before: 0).isEmpty)
        precondition(VoiceConsistency.previous(captions, before: -1).isEmpty)
        precondition(VoiceConsistency.previous([], before: 4).isEmpty)
        let targets = Array(captions[10..<12])
        let items = [
            TranslationResult.Item(id: 11, text: "엄마, 괜찮아요?", note: ""),
            TranslationResult.Item(id: 10, text: "네, 좋아요.", note: ""),
        ]
        let draft = try AutomaticReview.draftCaptions(items, sources: targets)
        precondition(draft.map(\.id) == [10, 11] && draft[0].translation == "네, 좋아요.")
        precondition(
            zip(draft, targets).allSatisfy {
                $0.source == $1.source && $0.timing == $1.timing && $0.number == $1.number
            })
        precondition(targets[0].translation == "말투-10")
        do {
            _ = try AutomaticReview.draftCaptions([items[0], items[0]], sources: targets);
            fatalError("Duplicate draft accepted")
        } catch is OutputFailure {}
        do {
            _ = try AutomaticReview.draftCaptions([items[0]], sources: targets); fatalError("Missing draft accepted")
        } catch is OutputFailure {}
        var emptyTargets = targets
        for i in emptyTargets.indices { emptyTargets[i].translation = "" }
        let savedDraft = ReviewDraft(context: "same", captions: draft)
        precondition(savedDraft.matches(emptyTargets, context: "same"))
        precondition(!savedDraft.matches(emptyTargets, context: "new policy"))
        precondition(!savedDraft.matches(targets, context: "same"))
        emptyTargets[0].source = "changed"
        precondition(!savedDraft.matches(emptyTargets, context: "same"))
        let unchanged = captions
        _ = VoiceConsistency.previous(captions, before: 100)
        precondition(captions == unchanged)
        print(
            "PASS: immediate preceding dialogue included, targets excluded, boundaries safe, original captions unchanged"
        )
    }
}
