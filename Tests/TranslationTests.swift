import Foundation
@main struct TranslationTests {
    static func main() async throws {
        func json(_ text: String, id: Int = 0) -> String {
            String(
                data: try! JSONSerialization.data(withJSONObject: ["items": [["id": id, "text": text, "note": ""]]]),
                encoding: .utf8)!
        }
        var calls = 0
        let items = try await TranslationRecovery.perform(onWait: { _ in }, sleep: { _ in }) { correction in
            calls += 1
            if calls == 1 { return try APIClient.validate(json("Hello there"), ids: [0]) }
            precondition(!correction.isEmpty)
            return try APIClient.validate(json("안녕하세요"), ids: [0])
        }
        precondition(calls == 2 && items[0].text == "안녕하세요")
        calls = 0
        do {
            _ = try await TranslationRecovery.perform(onWait: { _ in }, sleep: { _ in }) { _ in
                calls += 1; return try APIClient.validate("{invalid", ids: [0])
            }
            fatalError("Should exhaust retries")
        } catch { precondition(calls == 4) }
        calls = 0
        do {
            _ = try await TranslationRecovery.perform(onWait: { _ in }, sleep: { _ in }) { _ in
                calls += 1; throw AppError("billing")
            }
            fatalError("Should stop")
        } catch { precondition(calls == 1) }
        calls = 0
        let result = try await TranslationRecovery.perform(onWait: { _ in }, sleep: { _ in }) { _ in
            calls += 1; if calls == 1 { throw URLError(.timedOut) }
            return try APIClient.validate(json("돌아왔어"), ids: [0])
        }
        precondition(calls == 2 && result.count == 1)
        do {
            _ = try await TranslationRecovery.perform(onWait: { _ in }, sleep: { _ in throw CancellationError() }) {
                _ in throw OutputFailure("empty")
            }
            fatalError("Cancellation swallowed")
        } catch is CancellationError {} catch { fatalError("Wrong cancellation error") }
        _ = try APIClient.validate(json("<i>안녕</i>"), ids: [0])
        _ = try APIClient.validate(json("♪"), ids: [0])
        do {
            _ = try APIClient.validate(json("<i>Hello</i>"), ids: [0]); fatalError("Foreign output accepted")
        } catch is OutputFailure {}
        var failures: [String] = []
        var completed: [Int] = []
        for id in 0..<3 {
            let batch = try await TranslationBatch.process(
                operation: {
                    try await TranslationRecovery.perform(onWait: { _ in }, sleep: { _ in }) { _ in
                        if id == 1 { throw OutputFailure("ID mismatch") }
                        return [TranslationResult.Item(id: id, text: "성공", note: "")]
                    }
                }, onFailure: { failures.append($0) })
            completed.append(contentsOf: batch.map(\.id))
        }
        precondition(completed == [0, 2] && failures.count == 1)
        do {
            _ = try await TranslationBatch.process(
                operation: { throw CancellationError() }, onFailure: { _ in fatalError("Cancelled batch skipped") })
            fatalError("Cancellation lost")
        } catch is CancellationError {}
        do {
            _ = try await TranslationBatch.process(
                operation: { throw AppError("billing") }, onFailure: { _ in fatalError("Billing skipped") })
            fatalError("Billing lost")
        } catch is AppError {}
        print("PASS: skip exhausted batch, continue later batches, propagate cancellation/billing")
        print(
            "PASS: Korean correction retry, malformed output cap, billing no retry, timeout recovery, cancellation, markup and musical symbols"
        )
    }
}
