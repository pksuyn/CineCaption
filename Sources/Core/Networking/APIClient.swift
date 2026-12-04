import Foundation

/// Client for the OpenAI Responses API with retries, validation and diagnostics.
struct APIClient {
    var allowsPaidRequests = false
    let key: String
    let model: String
    var onWait: (String) async -> Void = { _ in }
    var onDiagnostic: (String) async -> Void = { _ in }
    func request(instructions: String, input: String, schema: [String: Any]? = nil, web: Bool = false) async throws
        -> APIReply
    {
        guard allowsPaidRequests else {
            throw AppError("추가 결제 방지 모드입니다. ChatGPT에서 작업한 결과를 가져와 주세요. 유료 API 요청은 전송하지 않았습니다.")
        }
        var body: [String: Any] = [
            "model": model, "instructions": instructions, "input": input, "store": false, "max_output_tokens": 12000,
        ]
        if web {
            body["tools"] = [["type": "web_search"]]
            body["tool_choice"] = "required"
        }
        if let schema {
            body["text"] = [
                "format": ["type": "json_schema", "name": "translations", "strict": true, "schema": schema]
            ]
        }
        var request = RequestDiagnostics.request(url: URL(string: "https://api.openai.com/v1/responses")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 240
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let data = try await RetryTransport.perform(request, key: key, onWait: onWait, onDiagnostic: onDiagnostic)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            json["status"] as? String == "completed", let output = json["output"] as? [[String: Any]]
        else { throw OutputFailure("응답이 끝까지 생성되지 않았습니다.") }
        var text = output.flatMap { $0["content"] as? [[String: Any]] ?? [] }.filter {
            $0["type"] as? String == "output_text"
        }.compactMap { $0["text"] as? String }.joined()
        let refused = output.flatMap { $0["content"] as? [[String: Any]] ?? [] }.contains {
            $0["type"] as? String == "refusal"
        }
        if refused { throw AppError("모델이 이 요청을 거절했습니다. 이 경우 자동으로 재시도하지 않습니다.") }
        guard !text.isEmpty else { throw OutputFailure("번역 결과가 비어 있습니다.") }
        if web && !output.contains(where: { $0["type"] as? String == "web_search_call" }) {
            throw AppError("웹 검색이 실행되지 않았습니다. 검색 지원 모델을 확인해 주세요.")
        }
        let sources = output.flatMap { $0["content"] as? [[String: Any]] ?? [] }.flatMap {
            $0["annotations"] as? [[String: Any]] ?? []
        }.compactMap { annotation -> WebSource? in
            guard annotation["type"] as? String == "url_citation", let url = annotation["url"] as? String,
                let parsed = URL(string: url), ["http", "https"].contains(parsed.scheme ?? "")
            else { return nil }
            return WebSource(title: annotation["title"] as? String ?? url, url: url)
        }
        if web && sources.isEmpty { throw AppError("검색 출처를 확보하지 못했습니다. 영화 제목과 개봉 연도를 확인한 뒤 다시 검색해 주세요.") }
        // Attach each API-provided citation at its actual location as a Markdown link.
        if web {
            text = output.flatMap { $0["content"] as? [[String: Any]] ?? [] }.filter {
                $0["type"] as? String == "output_text"
            }.map { content -> String in
                var body = content["text"] as? String ?? ""
                let annotations = (content["annotations"] as? [[String: Any]] ?? []).sorted {
                    ($0["start_index"] as? Int ?? 0) > ($1["start_index"] as? Int ?? 0)
                }
                for item in annotations {
                    guard let start = item["start_index"] as? Int, let end = item["end_index"] as? Int,
                        let url = item["url"] as? String, let parsed = URL(string: url),
                        ["http", "https"].contains(parsed.scheme ?? ""), start >= 0, end >= start,
                        end <= body.unicodeScalars.count
                    else { continue }
                    let a = body.unicodeScalars.index(body.unicodeScalars.startIndex, offsetBy: start)
                    let b = body.unicodeScalars.index(body.unicodeScalars.startIndex, offsetBy: end)
                    let title = (item["title"] as? String ?? "출처").replacingOccurrences(of: "[", with: "(")
                        .replacingOccurrences(of: "]", with: ")")
                    body.replaceSubrange(
                        a..<b, with: "[출처: \(title)](\(url.replacingOccurrences(of: ")", with: "%29")))")
                }
                return body
            }.joined(separator: "\n")
        }
        var seen = Set<String>()
        return APIReply(text: text, sources: sources.filter { seen.insert($0.url).inserted })
    }
    static let schema: [String: Any] = [
        "type": "object", "additionalProperties": false, "required": ["items"],
        "properties": [
            "items": [
                "type": "array",
                "items": [
                    "type": "object", "additionalProperties": false, "required": ["id", "text", "note"],
                    "properties": ["id": ["type": "integer"], "text": ["type": "string"], "note": ["type": "string"]],
                ],
            ]
        ],
    ]
    static func validate(_ response: String, ids: [Int], sources: [Caption] = [], preserveLayout: Bool = false) throws
        -> [TranslationResult.Item]
    {
        let items: [TranslationResult.Item]
        do { items = try JSONDecoder().decode(TranslationResult.self, from: Data(response.utf8)).items } catch {
            throw OutputFailure("번역 응답의 형식이 올바르지 않습니다.")
        }
        let returned = items.map(\.id)
        guard items.count == ids.count, Set(returned) == Set(ids) else {
            throw OutputFailure(
                "대사 구성이 요청과 달라요. 요청 \(ids.count)개 · 응답 \(returned.count)개 · 누락 \(Set(ids).subtracting(returned).count)개. 각 대상 ID가 한 번씩 포함된 답변을 가져와 주세요."
            )
        }
        for item in items {
            guard !item.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw OutputFailure("ID \(item.id)의 번역이 비어 있습니다. 한국어 번역을 반환하세요.")
            }
            guard !item.text.contains("\n\n") else {
                throw OutputFailure("ID \(item.id)에 빈 줄이 있습니다. 문단 사이 빈 줄 없이 반환하세요.")
            }
        }
        for item in items where item.text.range(of: "(?m)^\\s*/\\s+", options: .regularExpression) != nil {
            if !sources.contains(where: { $0.id == item.id && $0.source.contains("/") }) {
                throw OutputFailure("줄바꿈 구분용 슬래시를 제거하고 실제 줄바꿈으로 반환하세요.")
            }
        }
        for item in items {
            if let issue = KoreanRegister.issue(item.text) { throw OutputFailure("ID \(item.id): " + issue) }
        }
        let foreign = items.filter { item in
            let plain = item.text.replacingOccurrences(of: "<[^>]*>", with: "", options: .regularExpression)
            return plain.range(of: "[가-힣ㄱ-ㅎㅏ-ㅣ]", options: .regularExpression) == nil
                && plain.range(of: "\\p{L}", options: .regularExpression) != nil
        }
        guard foreign.isEmpty else { throw OutputFailure("한국어가 없는 번역이 있습니다. 대상 ID: \(foreign.map(\.id))") }
        for source in sources where SubtitleLayout.speakerCount(source.source) >= 2 {
            if let item = items.first(where: { $0.id == source.id }),
                SubtitleLayout.speakerCount(item.text) != SubtitleLayout.speakerCount(source.source)
            {
                throw OutputFailure("ID \(source.id)의 화자 구분이 누락됐습니다. 원문 각 화자의 대사를 '- '로 시작하는 별도 줄로 반환하세요.")
            }
        }
        return items.map { item in
            let unchanged = sources.first(where: { $0.id == item.id })?.translation == item.text
            return TranslationResult.Item(
                id: item.id, text: unchanged || preserveLayout ? item.text : SubtitleLayout.format(item.text),
                note: item.note)
        }
    }
}

/// Text and sources returned by one API call.
struct APIReply {
    var text: String
    var sources: [WebSource]
}

/// An API error with enough detail to decide whether to retry.
struct APIFailure: Error {
    let status: Int
    let code: String
    let type: String
    let detail: String
    init(status: Int, data: Data, key: String) {
        self.status = status
        let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let e = root?["error"] as? [String: Any] ?? [:]
        code = e["code"] as? String ?? "unknown"
        type = e["type"] as? String ?? "unknown"
        var message = e["message"] as? String ?? "상세 응답 없음"
        if !key.isEmpty { message = message.replacingOccurrences(of: key, with: "[키 숨김]") }
        detail = String(
            message.replacingOccurrences(of: "sk-[A-Za-z0-9_-]+", with: "[키 숨김]", options: .regularExpression).prefix(
                1000))
    }
    var needsAccountReview: Bool {
        let billing = [
            "insufficient_quota", "credit_balance_exhausted", "organization_spend_limit_exceeded",
            "project_spend_limit_exceeded", "organization_usage_limit_exceeded", "billing_hard_limit_reached",
        ]
        return billing.contains(code) || type == "insufficient_quota" || status == 401
    }
    var retryable: Bool {
        guard !needsAccountReview else { return false }
        if [500, 502, 503, 504].contains(status) { return true }
        guard status == 429 else { return false }
        return ["rate_limit_exceeded", "slow_down"].contains(code) || type == "rate_limit_error"
    }
    var message: String {
        let reason: String
        switch code {
        case "credit_balance_exhausted":
            reason =
                "서버가 이 요청에 ‘크레딧 없음’으로 응답했습니다. 앱은 실제 결제 잔액을 조회하지 않았습니다. 잔액이 남아 있다면 추가 결제하지 말고 ‘연결 진단’의 요청 ID·키 끝자리와 결제 조직을 확인하세요."
        case "insufficient_quota":
            reason =
                "이 API 키에 적용되는 잔액 또는 사용 할당량이 부족합니다. 충전한 조직·프로젝트와 키의 소속, 결제 반영 상태를 확인해 주세요. 추가 충전이 필요한지는 이 오류만으로 확정할 수 없습니다."
        case "organization_spend_limit_exceeded", "project_spend_limit_exceeded", "organization_usage_limit_exceeded",
            "billing_hard_limit_reached":
            reason = "크레딧과 별개인 조직 또는 프로젝트 사용 한도에 도달했습니다. 해당 키의 조직·프로젝트 한도를 확인해 주세요."
        default:
            if status >= 500 {
                reason = "서버의 일시적인 오류가 계속되고 있어요. 잠시 후 이어서 실행해 주세요."
            } else if retryable {
                reason = "일시적인 요청 속도·처리량 제한입니다. 자동 재시도 후에도 제한이 계속됩니다. 잠시 후 이어서 실행해 주세요."
            } else if status == 401 {
                reason = "API 키 인증에 실패했습니다."
            } else if status == 404 {
                reason = "모델을 찾을 수 없거나 이 키에 사용 권한이 없습니다. 모델 이름을 확인해 주세요."
            } else {
                reason = "API 요청이 처리되지 않았습니다. 아래 상세 원인을 확인해 주세요."
            }
        }
        return "\(reason)\n\nHTTP \(status) · \(code) · \(type)\n\(detail)"
    }
}

/// Raised when billing or account access must be fixed before continuing.
struct AccountReviewRequired: LocalizedError {
    let failure: APIFailure
    var errorDescription: String? { failure.message }
}

/// Retry timing for rate-limited and failed requests.
enum RetryTransport {
    static func delay(_ header: String?, attempt: Int, now: Date = Date()) -> Double {
        if let h = header, let seconds = Double(h), seconds.isFinite { return max(0, seconds) }
        if let h = header {
            let format = DateFormatter()
            format.locale = Locale(identifier: "en_US_POSIX")
            format.timeZone = TimeZone(secondsFromGMT: 0)
            format.dateFormat = "EEE, dd MMM yyyy HH:mm:ss z"
            if let date = format.date(from: h) { return max(0, date.timeIntervalSince(now)) }
        }
        return pow(2, Double(attempt)) * 15
    }
    static func perform(
        _ request: URLRequest, key: String, onWait: @escaping (String) async -> Void,
        onDiagnostic: (String) async -> Void = { _ in },
        send: (URLRequest) async throws -> (Data, URLResponse) = { try await URLSession.shared.data(for: $0) },
        sleep: (Double) async throws -> Void = { try await Task.sleep(nanoseconds: UInt64($0 * 1_000_000_000)) }
    ) async throws -> Data {
        for attempt in 0...3 {
            try Task.checkCancellation()
            let (data, response) = try await send(request)
            guard let http = response as? HTTPURLResponse else { throw AppError("서버 응답을 확인할 수 없습니다.") }
            await onDiagnostic(RequestDiagnostics.report(request: request, response: http, data: data, key: key))
            if (200..<300).contains(http.statusCode) { return data }
            let failure = APIFailure(status: http.statusCode, data: data, key: key)
            if failure.needsAccountReview { throw AccountReviewRequired(failure: failure) }
            let wait = delay(http.value(forHTTPHeaderField: "Retry-After"), attempt: attempt)
            guard failure.retryable, attempt < 3, wait <= 600 else { throw AppError(failure.message) }
            await onWait("일시적인 요청 오류 · 약 \(Int(ceil(wait)))초 후 자동 재시도 (\(attempt + 1)/3). 중지할 수 있습니다.")
            try await sleep(wait)
            await onWait("자동 재시도 중 · 완료한 작업은 유지됩니다")
        }
        throw AppError("요청을 완료하지 못했습니다.")
    }
}

/// Default usage policy for paid requests in tests.
enum UsagePolicy { static let paidRequestsEnabled = false }
