import Foundation
@main struct OfflineExchangeTests {
    static func main() async throws {
        precondition(!UsagePolicy.paidRequestsEnabled)
        do {
            _ = try await APIClient(key: "unused", model: "unused").request(instructions: "", input: "");
            fatalError("paid request allowed")
        } catch is AppError {}
        var p = Project()
        p.captions = (0..<51).map {
            Caption(
                id: $0, number: String($0 + 1), timing: "00:00:01,000 --> 00:00:02,000", source: "Hello",
                translation: "오늘\n만나요")
        }
        let ticket = try OfflineExchange.prepare(project: &p, request: "오늘을 내일로", batchSize: 50)
        precondition(ticket.captions.count == 50)
        let restored = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(p))
        precondition(restored.offlineExchange?.token == ticket.token)
        func reply(_ token: String) throws -> String {
            let items = ticket.captions.map { ["id": $0.id, "text": "내일\n만나요", "note": "날짜 변경"] as [String: Any] }
            return String(
                data: try JSONSerialization.data(withJSONObject: ["request_id": token, "items": items]), encoding: .utf8
            )!
        }
        do {
            try OfflineExchange.receive(reply("wrong"), project: &p); fatalError("wrong request accepted")
        } catch is AppError {}
        var changed = p; changed.captions[0].translation = "사용자 수정"
        do {
            try OfflineExchange.receive(reply(ticket.token), project: &changed); fatalError("stale accepted")
        } catch is AppError {}
        try OfflineExchange.receive(reply(ticket.token), project: &p)
        precondition(p.captions[0].translation == "오늘\n만나요")
        precondition(p.wholeRevision?.processed.count == 50 && p.offlineExchange == nil)
        let next = try OfflineExchange.prepare(project: &p, request: "오늘을 내일로", batchSize: 50)
        precondition(next.captions.map(\.id) == [50])
        p.offlineExchange = nil
        try WholeEdit.apply(to: &p)
        precondition(p.captions[0].translation == "내일\n만나요" && p.captions[50].translation == "오늘\n만나요")
        var all = Project(); all.captions = p.captions
        let entire = try OfflineExchange.prepare(project: &all, request: "전체 요청", batchSize: 0)
        precondition(entire.captions.count == 51)
        let same = try OfflineExchange.prepare(project: &all, request: "전체 요청", batchSize: 50)
        precondition(same.token == entire.token && same.captions.count == 51)
        func partial(_ ids: [Int]) throws -> String {
            String(
                data: try JSONSerialization.data(withJSONObject: [
                    "request_id": entire.token,
                    "items": ids.map { ["id": $0, "text": "내일\n만나요", "note": "변경"] as [String: Any] },
                ]), encoding: .utf8)!
        }
        for ids in [[0, 0], [9999]] {
            do {
                try OfflineExchange.receive(partial(ids), project: &all); fatalError("invalid subset accepted")
            } catch is AppError {}
            precondition(all.wholeRevision?.processed.isEmpty == true)
        }
        for (input, message) in [
            ("{\"request_id\":\"test\",\"items\":[", "중간에 잘렸"), ("{\"items\":[]}", "요청 번호(request_id)가 없"),
            ("{\"request_id\":\"wrong\",\"items\":[]}", "다른 요청"),
        ] {
            do { try OfflineExchange.receive(input, project: &all); fatalError("bad envelope accepted") } catch {
                precondition(error.localizedDescription.contains(message))
            }
            precondition(all.wholeRevision?.processed.isEmpty == true && all.offlineExchange?.token == entire.token)
        }
        try OfflineExchange.receive(partial([0, 1]), project: &all)
        precondition(all.wholeRevision?.processed.count == 2)
        precondition(all.offlineExchange?.captions.count == 49 && all.offlineExchange?.token == entire.token)
        precondition(all.captions[0].translation == p.captions[0].translation)
        try OfflineExchange.receive(partial(Array(2..<51)), project: &all)
        precondition(all.offlineExchange == nil && all.wholeRevision?.processed.count == 51)
        do { _ = try APIClient.validate("{\"items\":[]}", ids: Array(0..<2170)); fatalError("missing accepted") } catch
        { precondition(error.localizedDescription.count < 250) }
        let captionsBeforeReset = p.captions
        p.resetRevisionWork()
        precondition(p.wholeRevision == nil && p.offlineExchange == nil)
        precondition(p.wholeRevisionHistory?.isEmpty == false)
        let captionsAfterReset = p.captions
        precondition(captionsAfterReset == captionsBeforeReset)
        let fresh = try OfflineExchange.prepare(project: &p, request: "오늘을 내일로", batchSize: 0)
        precondition(fresh.captions.count == 51 && p.wholeRevision?.processed.isEmpty == true)
        var scoped = p
        let savedCaptions = scoped.captions.map(\.translation)
        scoped.beginRevision(WholeRevision(request: "second"))
        let previous = scoped.wholeRevisionHistory!.count - 1
        scoped.resumeRevisionRequest(at: previous)
        precondition(scoped.wholeRevision?.request == "오늘을 내일로")
        precondition(scoped.offlineExchange == nil)
        let activeRequest = scoped.wholeRevision?.request
        scoped.clearRevisionRequest(at: 0)
        precondition(scoped.wholeRevision?.request == activeRequest)
        scoped.clearRevisionRequest(at: -1)
        precondition(scoped.wholeRevision == nil)
        scoped.clearAllRevisionWork()
        precondition(scoped.wholeRevisionHistory == nil && scoped.offlineExchange == nil)
        precondition(scoped.captions.map(\.translation) == savedCaptions)
        var newRequestProject = Project(); newRequestProject.captions = p.captions
        let oldTicket = try OfflineExchange.prepare(project: &newRequestProject, request: "old request", batchSize: 0)
        let newTicket = try OfflineExchange.prepare(project: &newRequestProject, request: "new request", batchSize: 0)
        precondition(newTicket.token != oldTicket.token && newTicket.request == "new request")
        precondition(newRequestProject.wholeRevisionHistory?.last?.request == "old request")
        precondition(newRequestProject.wholeRevision?.processed.isEmpty == true)
        print(
            "PASS: paid API hard block, 50-item batches, restart persistence, request identity/stale guards, preview-only import, exact line-break apply"
        )
    }
}
