import Foundation
@main struct RecoveryTests {
    static func main() async throws {
        let request = URLRequest(url: URL(string: "https://example.invalid")!)
        func payload(_ code: String, _ type: String = "rate_limit_error") -> Data {
            try! JSONSerialization.data(withJSONObject: [
                "error": ["code": code, "type": type, "message": "diagnostic sk-test-secret"]
            ])
        }
        func response(_ status: Int) -> HTTPURLResponse {
            HTTPURLResponse(
                url: request.url!, statusCode: status, httpVersion: nil, headerFields: ["Retry-After": "0"])!
        }
        for status in [500, 502, 503, 504] {
            var attempts = 0
            _ = try await RetryTransport.perform(
                request, key: "", onWait: { _ in },
                send: { _ in
                    attempts += 1
                    return attempts < 3
                        ? (payload("server_error", "server_error"), response(status)) : (Data(), response(200))
                }, sleep: { _ in })
            precondition(attempts == 3)
        }
        let signature = AnalysisCheckpoint.signature(for: ["model", "prompt", "source"])
        precondition(signature != AnalysisCheckpoint.signature(for: ["model", "prompt", "changed"]))
        precondition(AnalysisCheckpoint.signature(for: ["a", "bc"]) != AnalysisCheckpoint.signature(for: ["ab", "c"]))
        var checkpointProject = Project()
        checkpointProject.analysisCheckpoint = AnalysisCheckpoint(signature: signature, notes: ["completed chunk"])
        let checkpointRestored = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(checkpointProject))
        precondition(checkpointRestored.analysisCheckpoint?.notes == ["completed chunk"])
        var calls = 0, waits = 0
        let recovered = try await RetryTransport.perform(
            request, key: "sk-test-secret", onWait: { _ in },
            send: { _ in
                calls += 1
                return calls < 3 ? (payload("rate_limit_exceeded"), response(429)) : (Data("ok".utf8), response(200))
            }, sleep: { _ in waits += 1 })
        precondition(calls == 3 && waits == 2 && String(data: recovered, encoding: .utf8) == "ok")
        for code in [
            "insufficient_quota", "credit_balance_exhausted", "organization_spend_limit_exceeded",
            "project_spend_limit_exceeded", "unknown",
        ] {
            var count = 0
            do {
                _ = try await RetryTransport.perform(
                    request, key: "sk-test-secret", onWait: { _ in },
                    send: { _ in
                        count += 1; return (payload(code, "insufficient_quota"), response(429))
                    }, sleep: { _ in fatalError("Billing must not retry") })
                fatalError("Expected billing error")
            } catch { precondition(count == 1 && !error.localizedDescription.contains("sk-test-secret")) }
        }
        calls = 0
        do {
            _ = try await RetryTransport.perform(
                request, key: "", onWait: { _ in },
                send: { _ in
                    calls += 1; return (payload("slow_down"), response(429))
                }, sleep: { _ in })
            fatalError("Must stop after retries")
        } catch { precondition(calls == 4) }
        do {
            _ = try await RetryTransport.perform(
                request, key: "", onWait: { _ in }, send: { _ in (payload("slow_down"), response(429)) },
                sleep: { _ in throw CancellationError() })
            fatalError("Cancellation swallowed")
        } catch is CancellationError {} catch { fatalError("Wrong cancellation") }
        precondition(RetryTransport.delay("60", attempt: 0) == 60)
        precondition(RetryTransport.delay(nil, attempt: 2) == 60)
        precondition(
            RetryTransport.delay("Thu, 01 Jan 1970 00:01:00 GMT", attempt: 0, now: Date(timeIntervalSince1970: 0)) == 60
        )
        let primary = try SRT.parse(
            "1\n00:00:01,000 --> 00:00:03,000\nHello\n\n2\n00:00:03,000 --> 00:00:05,000\nGoodbye")
        let reference = try SRT.parse(
            "20\n00:00:01,500 --> 00:00:04,000\nHola\n\n30\n00:00:06,000 --> 00:00:08,000\nAdiós")
        precondition(Bilingual.matches([primary[0]], in: reference).map(\.number) == ["20"])
        precondition(Bilingual.matches([primary[1]], in: reference).map(\.number) == ["20"])
        precondition(Bilingual.matches(primary, in: []).isEmpty)
        var project = Project(); project.captions = primary; project.reference = reference;
        project.referenceName = "Spanish.srt"
        let encoded = try JSONEncoder().encode(project)
        let restored = try JSONDecoder().decode(Project.self, from: encoded)
        precondition(restored.reference == reference)
        var legacy = try JSONSerialization.jsonObject(with: encoded) as! [String: Any]
        legacy.removeValue(forKey: "reference"); legacy.removeValue(forKey: "referenceName");
        legacy.removeValue(forKey: "referenceRevision")
        let legacyProject = try JSONDecoder().decode(Project.self, from: JSONSerialization.data(withJSONObject: legacy))
        precondition(legacyProject.reference == nil && legacyProject.captions == primary)
        print(
            "PASS: transient recovery, billing no-retry, capped attempts, cancellation, Retry-After, credential redaction, timeline matching, legacy project compatibility"
        )
    }
}
