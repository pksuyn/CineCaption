import Foundation
@main struct DiagnosticsTests {
    static func main() async throws {
        let key = "sk-test-diagnostic-placeholder-ABCD"
        var request = RequestDiagnostics.request(url: URL(string: "https://api.openai.com/v1/responses")!)
        request.httpBody = try JSONSerialization.data(withJSONObject: ["model": "test", "input": "private subtitle"])
        precondition(request.cachePolicy == .reloadIgnoringLocalCacheData)
        let data = Data(
            #"{"error":{"code":"credit_balance_exhausted","type":"insufficient_quota","message":"private message"}}"#
                .utf8)
        let response = HTTPURLResponse(
            url: request.url!, statusCode: 429, httpVersion: nil,
            headerFields: ["x-request-id": "req_test", "openai-project": "test-project"])!
        let report = RequestDiagnostics.report(request: request, response: response, data: data, key: key)
        precondition(
            report.contains("req_test") && report.contains("ABCD") && report.contains("credit_balance_exhausted"))
        precondition(
            !report.contains(key) && !report.contains("private subtitle") && !report.contains("private message"))
        var sends = 0; var reports = 0
        do {
            _ = try await RetryTransport.perform(
                request, key: key, onWait: { _ in }, onDiagnostic: { _ in reports += 1 },
                send: { _ in
                    sends += 1; return (data, response)
                }, sleep: { _ in fatalError("Billing retried") })
            fatalError("Billing swallowed")
        } catch let issue as AccountReviewRequired { precondition(issue.failure.code == "credit_balance_exhausted") }
        precondition(sends == 1 && reports == 1)
        print("PASS: request diagnostics, sensitive content excluded, billing stops once, cache bypass")
    }
}
