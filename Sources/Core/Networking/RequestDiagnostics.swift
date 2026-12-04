import Foundation

/// Builds a redacted summary of an API response for the connection diagnostics screen.
enum RequestDiagnostics {
    static func report(request: URLRequest, response: HTTPURLResponse, data: Data, key: String) -> String {
        func clean(_ value: String) -> String {
            var s = value
            if !key.isEmpty { s = s.replacingOccurrences(of: key, with: "[키 숨김]") }
            return String(
                s.replacingOccurrences(of: "sk-[A-Za-z0-9_-]+", with: "[키 숨김]", options: .regularExpression).prefix(200)
            )
        }
        let model =
            ((try? JSONSerialization.jsonObject(with: request.httpBody ?? Data())) as? [String: Any])?["model"]
            as? String ?? "미확인"
        var rows = [
            "시각(UTC): " + ISO8601DateFormatter().string(from: Date()), "서버: " + (request.url?.host ?? "미확인"),
            "모델: " + clean(model), "키 끝 4자리: …" + (key.count >= 8 ? String(key.suffix(4)) : "미입력"),
            "HTTP: \(response.statusCode)",
        ]
        for name in ["x-request-id", "date", "openai-organization", "openai-project", "retry-after"] {
            rows.append(name + ": " + clean(response.value(forHTTPHeaderField: name) ?? "서버 미제공"))
        }
        if let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
            if let error = root["error"] as? [String: Any] {
                rows.append("오류 코드: " + clean(error["code"] as? String ?? "unknown"))
                rows.append("오류 유형: " + clean(error["type"] as? String ?? "unknown"))
            }
            if let usage = root["usage"] as? [String: Any] {
                for name in ["input_tokens", "output_tokens"] {
                    if let count = usage[name] as? Int { rows.append(name + ": \(count)") }
                }
            }
        }
        return rows.joined(separator: "\n")
    }
    static func request(url: URL) -> URLRequest {
        var r = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        r.setValue("no-store", forHTTPHeaderField: "Cache-Control")
        return r
    }
}
