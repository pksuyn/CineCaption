import SwiftUI
import AppKit
import UniformTypeIdentifiers

extension ContentView {
    func accountReviewBanner(_ issue: APIFailure) -> some View {
        HStack(alignment: .center, spacing: 24) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Image(systemName: "pause.circle.fill")
                        .font(.system(size: 20)).foregroundStyle(.red).frame(width: 24)
                    Text("연결 확인이 필요합니다")
                        .font(.system(size: 20, weight: .bold)).foregroundStyle(.red)
                }
                Text(issue.status == 401 ? "작업은 저장됐으니 상단 AI 설정에서 API 키를 확인해 주세요." : "작업은 저장됐으니 잔액과 연결된 조직을 확인해 주세요.")
                    .studioText(15).padding(.leading, 34)
            }.frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 12) {
                Button("진단 보기") { showDiagnostics = true }
                Link(
                    "잔액·조직 확인",
                    destination: URL(string: "https://platform.openai.com/settings/organization/billing/overview")!)
            }.buttonStyle(StudioButtonStyle()).fixedSize()
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Color.orange.opacity(0.09))
    }

    func modalLayout<Content: View, Footer: View>(
        _ title: String, @ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer
    ) -> some View {
        VStack(spacing: 0) {
            Text(title).font(.system(size: 20, weight: .bold))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24).padding(.top, 28).padding(.bottom, 24)
                .fixedSize(horizontal: false, vertical: true)
            Divider()
            content().frame(maxWidth: .infinity, alignment: .leading)
            Divider()
            HStack(spacing: 12) { footer() }.buttonStyle(StudioButtonStyle()).padding(24).fixedSize(
                horizontal: false, vertical: true)
        }.background(StudioDesign.surface).presentationCornerRadius(16)
    }
    var resumeMethodSheet: some View {
        modalLayout("이어서 다듬기") {
            VStack(alignment: .leading, spacing: 20) {
                Text("어떤 방식으로 수정할까요?").font(.system(size: 17, weight: .semibold))
                Text(offlineRequest).studioText(15).textSelection(.enabled)
                HStack(spacing: 12) {
                    Button("AI로 수정하기") {
                        resumeMethod = "ai"
                        showResumeMethod = false
                    }
                    Button("API로 수정하기") {
                        resumeMethod = "api"
                        showResumeMethod = false
                    }
                }.buttonStyle(StudioButtonStyle())
                Text("AI는 요청을 복사해 사용하고, API는 연결된 모델로 실행하며 사용 요금이 발생해요.")
                    .studioText(14).foregroundStyle(.secondary)
            }.padding(24)
        } footer: {
            Spacer()
            Button("취소") { showResumeMethod = false }.keyboardShortcut(.cancelAction)
        }.frame(width: 540)
    }
    var diagnosticsSheet: some View {
        modalLayout("API 연결 진단") {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("실제 요청의 최근 20개 응답입니다. 키 전체·자막·대화는 기록하지 않습니다. 잔액이 남았는데 오류가 반복되면 요청 ID와 발생 시각을 지원팀에 전달하세요.")
                        .studioText(15)
                    Text(
                        "현재 키 끝 4자리: …"
                            + (s.key.trimmingCharacters(in: .whitespacesAndNewlines).count >= 8
                                ? String(s.key.trimmingCharacters(in: .whitespacesAndNewlines).suffix(4)) : "미입력")
                    ).studioText(14)
                    Text(
                        s.diagnostics.isEmpty
                            ? "아직 이 실행에서 받은 서버 응답이 없습니다. 새 키를 AI 연결에 입력한 뒤 ‘이어하기’를 한 번 실행하세요."
                            : s.diagnostics.reversed().joined(separator: "\n\n────────\n\n")
                    ).font(.system(size: 14, design: .monospaced)).textSelection(.enabled).frame(
                        maxWidth: .infinity, alignment: .leading)
                }.padding(24)
            }.frame(minHeight: 0, maxHeight: .infinity)
        } footer: {
            Spacer()
            Button("진단 복사") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(s.diagnostics.reversed().joined(separator: "\n\n"), forType: .string)
            }.disabled(s.diagnostics.isEmpty)
            Button("닫기") { showDiagnostics = false }.keyboardShortcut(.cancelAction)
        }.frame(width: 620, height: 520)
    }
    func comparisonSheet(_ draft: WholeRevision) -> some View {
        modalLayout("수정 전후 비교") {
            VStack(spacing: 0) {
                Text(draft.request).font(.system(size: 17, weight: .semibold)).foregroundStyle(.primary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(16)
                    .background(StudioDesign.brand.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                    .padding(24).fixedSize(horizontal: false, vertical: true)
                Divider()
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        let changes = draft.changedItems
                        ForEach(Array(changes.enumerated()), id: \.element.id) { index, item in
                            // One stable child per item keeps off-screen cards lazy.
                            VStack(alignment: .leading, spacing: 20) {
                                if index > 0 { Divider().padding(.vertical, 4) }
                                HStack(alignment: .center, spacing: 12) {
                                    Text(
                                        "대사 \(s.project.captions.indices.contains(item.id) ? s.project.captions[item.id].number : String(item.id))"
                                    ).font(.system(size: 16, weight: .semibold))
                                    Text(item.timing).font(.system(size: 12, design: .monospaced)).lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                        .foregroundStyle(Color.black.opacity(0.6))
                                        .padding(.horizontal, 8).padding(.vertical, 4)
                                        .background(Color.white, in: RoundedRectangle(cornerRadius: 6))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 6).stroke(
                                                StudioDesign.border.opacity(0.5), lineWidth: 1))
                                }
                                VStack(alignment: .leading, spacing: 7) {
                                    Text("기준 원문").studioText(14).bold()
                                    Text(item.source).studioText(15).foregroundStyle(.primary).textSelection(.enabled)
                                }
                                VStack(alignment: .leading, spacing: 7) {
                                    Text("수정 전").studioText(14).bold().foregroundStyle(.orange)
                                    Text(item.before.isEmpty ? "(미번역)" : item.before).studioText(15).foregroundStyle(
                                        .primary
                                    ).textSelection(.enabled)
                                }
                                VStack(alignment: .leading, spacing: 7) {
                                    Text("수정 후").studioText(14).bold().foregroundStyle(.blue)
                                    Text(item.after).studioText(15).foregroundStyle(.primary).textSelection(.enabled)
                                }
                                if !item.reason.isEmpty {
                                    VStack(alignment: .leading, spacing: 7) {
                                        Text("검토 이유").studioText(14).bold().foregroundStyle(StudioDesign.positive)
                                        Text(item.reason.trimmingCharacters(in: .whitespacesAndNewlines)).studioText(15)
                                            .foregroundStyle(.primary)
                                            .textSelection(.enabled)
                                    }.frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }.multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }.padding(24)
                }.frame(minHeight: 0, maxHeight: .infinity)
            }
        } footer: {
            Spacer()
            Button("닫기") { comparisonSelection = nil }.keyboardShortcut(.cancelAction)
        }.frame(width: 780, height: 720)
    }
    var filmAISheet: some View {
        modalLayout("AI로 영화 분석하기") {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Picker("사용할 AI", selection: $externalAIService) {
                        ForEach(["ChatGPT", "Claude", "Gemini"], id: \.self) { Text($0) }
                    }.pickerStyle(.segmented)
                    Picker("분석 범위", selection: $filmAIMode) {
                        Text("영화 자료 조사").tag("영화 자료 조사")
                        Text("전체 자막 분석").tag("전체 자막 분석")
                    }.onChange(of: filmAIMode) { _, _ in
                        filmAIResponse = ""
                        filmAINotice = ""
                    }
                    Text(s.project.name).font(.system(size: 17, weight: .semibold))
                    HStack {
                        Button("요청 복사") {
                            var prompt =
                                "영화: \(s.project.name)\n개봉 연도: \(s.project.year)\n사용자 설명: \(s.project.background)\n말투 설정: \(s.project.voices)\n"
                            if filmAIMode == "영화 자료 조사" {
                                prompt +=
                                    "웹 검색으로 작품을 식별하고 시대·지역 배경, 인물 관계, 말투, 주제와 번역 주의점을 한국어로 정리해 주세요. 동명 작품을 혼합하지 말고 사실과 해석, 불확실성을 구분하세요. 공식 자료와 신뢰할 수 있는 출처 URL을 답변에 포함해 주세요. 답변은 일반 텍스트로 주세요."
                            } else {
                                prompt +=
                                    "조사 자료: \(s.project.research)\n전체 자막을 분석해 사건 순서, 인물별 존댓말·반말, 호칭, 이름·용어 통일표, 말투 변화와 오역 위험을 한국어 번역 지침으로 정리해 주세요. 근거 없는 화자 추정이나 초반 대사의 결말 스포일러를 피하세요. 답변은 일반 텍스트로 주세요.\n"
                                prompt += s.project.captions.map { "\($0.number) [\($0.timing)] \($0.source)" }.joined(
                                    separator: "\n")
                            }
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(prompt, forType: .string)
                            filmAIIdentity = s.identity
                            filmAINotice = "복사 완료"
                        }.disabled(filmAIMode == "전체 자막 분석" && s.project.captions.isEmpty)
                        Link("\(externalAIService) 열기", destination: externalAIURL)
                    }.buttonStyle(StudioButtonStyle())
                    if !filmAINotice.isEmpty { Text(filmAINotice).foregroundStyle(.secondary) }
                    Text("AI 답변 가져오기").font(.system(size: 16, weight: .semibold))
                    RequestTextEditor(text: $filmAIResponse, placeholder: "AI 답변 전체를 붙여넣으세요", height: 260)
                }.padding(24)
            }
        } footer: {
            Spacer()
            Button("닫기") { showFilmAI = false }
            Button("결과 가져오기") {
                guard filmAIIdentity == s.identity else {
                    filmAINotice = "영화 정보가 변경됐어요. 요청을 다시 복사해 주세요."
                    return
                }
                if filmAIMode == "영화 자료 조사" {
                    s.project.research = filmAIResponse.trimmingCharacters(in: .whitespacesAndNewlines)
                    s.project.researchIdentity = s.identity
                    s.project.sources = []
                    s.project.analysis = ""
                } else {
                    s.project.analysis = filmAIResponse.trimmingCharacters(in: .whitespacesAndNewlines)
                    s.project.analysisCheckpoint = nil
                    s.project.analysisSettings = s.settings
                }
                s.autosave(s.project)
                s.status = "AI 분석 결과를 가져왔어요."
                showFilmAI = false
            }.disabled(s.busy || filmAIResponse.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }.frame(width: 650, height: 680)
    }
    var offlineSheet: some View {
        modalLayout("AI로 자막 다듬기") {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text("선택한 AI에서 받은 답변을 가져와 자막에 적용해요. 기존 계정의 사용 한도 내에서 이용하며, 이 과정에는 API 비용이 들지 않아요.")
                        .studioText(15).foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("사용할 AI").studioText(14).foregroundStyle(.secondary)
                        HStack(spacing: 0) {
                            ForEach(["ChatGPT", "Claude", "Gemini"], id: \.self) { service in
                                Button {
                                    externalAIService = service
                                } label: {
                                    Text(service).font(
                                        .system(size: 15, weight: externalAIService == service ? .bold : .medium)
                                    )
                                    .foregroundStyle(externalAIService == service ? Color.primary : Color.secondary)
                                    .frame(maxWidth: .infinity).frame(height: 44)
                                    .contentShape(Rectangle())
                                    .overlay(alignment: .bottom) {
                                        Rectangle().fill(
                                            externalAIService == service ? Color.primary : StudioDesign.border
                                        ).frame(height: externalAIService == service ? 2 : 1)
                                    }
                                }.buttonStyle(.plain)
                                    .accessibilityLabel(service)
                                    .accessibilityAddTraits(externalAIService == service ? [.isSelected] : [])
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        Text("1. 요청 준비").font(.system(size: 16, weight: .semibold))
                        RequestTextEditor(text: $offlineRequest, placeholder: "어떻게 바꿀까요?", height: 90)
                        HStack(spacing: 12) {
                            Button("요청 복사") {
                                do {
                                    if s.busy && s.project.offlineExchange == nil {
                                        throw AppError("현재 작업이 진행 중이에요. 작업이 끝난 뒤 복사해 주세요.")
                                    }
                                    let ticket = try OfflineExchange.prepare(
                                        project: &s.project, request: offlineRequest, ids: offlineIDs,
                                        batchSize: offlineBatchSize)
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(ticket.prompt, forType: .string)
                                    s.autosave(s.project)
                                    offlineNotice = "복사 완료"
                                } catch { offlineError = error.localizedDescription }
                            }.buttonStyle(StudioButtonStyle())
                            Button {
                                showRangeOptions.toggle()
                            } label: {
                                HStack(spacing: 12) {
                                    Text("요청 범위").foregroundStyle(.secondary)
                                    Text(offlineBatchSize == 0 ? "전체" : "\(offlineBatchSize)개씩")
                                    Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold))
                                }
                            }.buttonStyle(StudioButtonStyle())
                                .accessibilityLabel("요청 범위")
                                .accessibilityValue(offlineBatchSize == 0 ? "전체" : "\(offlineBatchSize)개씩")
                                .popover(isPresented: $showRangeOptions, arrowEdge: .bottom) {
                                    VStack(spacing: 4) {
                                        ForEach([0, 50, 100, 200, 500], id: \.self) { count in
                                            Button {
                                                showRangeOptions = false
                                                guard count != offlineBatchSize else { return }
                                                if s.project.offlineExchange != nil {
                                                    nextBatchSize = count
                                                    confirmRangeChange = true
                                                } else {
                                                    offlineBatchSize = count
                                                }
                                            } label: {
                                                HStack {
                                                    Text(count == 0 ? "전체" : "\(count)개씩")
                                                    Spacer()
                                                    Image(systemName: "checkmark").opacity(
                                                        offlineBatchSize == count ? 1 : 0)
                                                }.font(.system(size: 14, weight: .medium))
                                                    .padding(.horizontal, 12).padding(.vertical, 10)
                                                    .background(
                                                        offlineBatchSize == count
                                                            ? StudioDesign.buttonNeutral : Color.clear,
                                                        in: RoundedRectangle(cornerRadius: 8)
                                                    )
                                                    .contentShape(Rectangle())
                                            }.buttonStyle(.plain)
                                        }
                                    }.padding(8).frame(width: 180)
                                }

                        }
                    }
                    Divider()
                    VStack(alignment: .leading, spacing: 12) {
                        Text("2. \(externalAIService)에서 실행").font(.system(size: 16, weight: .semibold))
                        Text("복사한 요청을 붙여넣어 전송한 뒤, 답변 전체를 복사하세요.").studioText(14).foregroundStyle(.secondary)
                        Link("\(externalAIService) 열기", destination: externalAIURL).buttonStyle(StudioButtonStyle())
                    }
                    Divider()
                    VStack(alignment: .leading, spacing: 12) {
                        Text("3. 답변 가져오기").font(.system(size: 16, weight: .semibold))
                        Text("AI 답변 전체를 그대로 붙여넣으세요.").studioText(14).foregroundStyle(.secondary)
                        Button("답변 파일 불러오기") {
                            let panel = NSOpenPanel()
                            panel.allowedContentTypes = [.json, .plainText]
                            panel.allowsMultipleSelection = false
                            panel.canChooseDirectories = false
                            panel.begin { result in
                                guard result == .OK, let url = panel.url else { return }
                                let access = url.startAccessingSecurityScopedResource()
                                defer { if access { url.stopAccessingSecurityScopedResource() } }
                                do { offlineResponse = try String(contentsOf: url, encoding: .utf8) } catch {
                                    offlineError = "파일을 읽지 못했어요. UTF-8 형식의 JSON 또는 텍스트 파일을 선택해 주세요."
                                }
                            }
                        }.buttonStyle(StudioButtonStyle())

                        TextEditor(text: $offlineResponse).font(.system(size: 13, design: .monospaced))
                            .scrollContentBackground(.hidden).padding(10).frame(height: 150)
                            .background(StudioDesign.surface, in: RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(StudioDesign.border))
                        Text("가져온 결과는 저장되며, 결과 화면에서 직접 적용할 수 있어요.").studioText(13).foregroundStyle(.secondary)
                    }
                }.padding(24)
            }.frame(minHeight: 0, maxHeight: .infinity)
        } footer: {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    let draft = s.project.wholeRevision
                    let matches = draft?.request == offlineRequest.trimmingCharacters(in: .whitespacesAndNewlines)
                    let reviewed = matches ? Set(draft?.processed ?? []).count : 0
                    let total = matches ? (draft?.captionCount ?? s.project.captions.count) : s.project.captions.count
                    HStack {
                        Text("검토 진행").font(.system(size: 14, weight: .semibold))
                        Spacer()
                        Text("\(reviewed) / \(total)").font(.system(size: 14, design: .monospaced)).foregroundStyle(
                            .secondary)
                    }
                    ProgressView(value: Double(reviewed), total: Double(max(1, total))).tint(StudioDesign.brand)
                    HStack(spacing: 16) {
                        if let pending = s.project.offlineExchange {
                            Label("답변 대기 \(pending.captions.count)개", systemImage: "clock").foregroundStyle(.secondary)
                        } else {
                            Text("남은 대사 \(max(0,total-reviewed))개").foregroundStyle(.secondary)
                        }
                        Spacer()
                        if offlineNotice == "복사 완료" {
                            Label("복사 완료", systemImage: "checkmark.circle.fill").foregroundStyle(StudioDesign.positive)
                        }
                    }.studioText(13)
                }
                HStack(spacing: 12) {
                    Button("모든 작업 초기화") {
                        resetRequestIndex = nil
                        confirmResetOffline = true
                    }.buttonStyle(.borderless).disabled(s.busy)
                    if s.project.offlineExchange != nil {
                        Button("요청 취소") {
                            s.project.offlineExchange = nil
                            s.autosave(s.project)
                            offlineNotice = "대기를 취소했어요. 기존 자막과 가져온 결과는 유지됩니다."
                        }.buttonStyle(.borderless)
                    }
                    Spacer()
                    Button("닫기") { showOffline = false }.keyboardShortcut(.cancelAction)
                    Button("결과 가져오기") {
                        do {
                            if s.busy { throw AppError("현재 작업이 끝난 뒤 결과를 가져와 주세요.") }
                            let previousProcessed = s.project.wholeRevision?.processed.count ?? 0
                            let previousChanges = s.project.wholeRevision?.changedItems.count ?? 0
                            try OfflineExchange.receive(offlineResponse, project: &s.project)
                            let importedCount = (s.project.wholeRevision?.processed.count ?? 0) - previousProcessed
                            let newChanges = (s.project.wholeRevision?.changedItems.count ?? 0) - previousChanges
                            s.autosave(s.project)
                            offlineResponse = ""
                            revisionHistoryIndex = -1
                            wholeInput = s.project.wholeRevision?.request ?? offlineRequest
                            phase = 2
                            tab = 3
                            s.status =
                                "결과 가져오기 완료 · \(importedCount)개 검토 · 수정 제안 \(newChanges)개 · 번역 유지 \(importedCount - newChanges)개"
                            offlineNotice = s.status
                            showOffline = false
                        } catch { offlineError = error.localizedDescription }
                    }.buttonStyle(StudioButtonStyle(primary: true))
                }
            }
        }.frame(width: 650, height: 720)
            .confirmationDialog("요청 범위를 바꿀까요?", isPresented: $confirmRangeChange, titleVisibility: .visible) {
                Button("범위 변경") {
                    s.project.offlineExchange = nil
                    offlineBatchSize = nextBatchSize
                    offlineNotice = ""
                    offlineResponse = ""
                    s.autosave(s.project)
                }
                Button("취소", role: .cancel) {}
            } message: {
                Text("기존에 복사한 요청의 답변 대기를 취소해요. 가져온 결과는 유지됩니다. 변경 후 ‘요청 복사’를 다시 눌러 주세요.")
            }
            .confirmationDialog("자막 다듬기 작업을 초기화할까요?", isPresented: $confirmResetOffline, titleVisibility: .visible) {
                Button("작업 초기화") { resetRevisionWork() }
                Button("취소", role: .cancel) {}
            } message: {
                Text("요청·검토 진행률·대기 중인 답변을 초기화해요. 선택한 요청 기록도 삭제해요. 전체 초기화는 모든 요청 기록을 삭제해요. 현재 자막과 이미 적용한 수정은 유지해요.")
            }
            .alert(
                "결과를 가져오지 못했어요",
                isPresented: Binding(get: { !offlineError.isEmpty }, set: { if !$0 { offlineError = "" } })
            ) {
                Button("확인") { offlineError = "" }
            } message: {
                Text(offlineError)
            }
    }
    var connectionSheet: some View {
        modalLayout("AI 연결 설정") {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("완료를 누르면 키를 이 컴퓨터의 키체인에 보관해요. 다음 실행에도 연결 설정이 유지돼요.").studioText(15).foregroundStyle(.secondary)
                    SecureField("OpenAI API 키", text: $s.key).textFieldStyle(StudioFieldStyle())
                    HStack(spacing: 10) {
                        Link(destination: URL(string: "https://platform.openai.com/api-keys")!) {
                            Label("API 키 발급·관리", systemImage: "arrow.up.right.square").frame(maxWidth: .infinity)
                        }
                        Link(
                            destination: URL(
                                string: "https://developers.openai.com/api/docs/guides/chatgpt-api-credits")!
                        ) {
                            Label("크레딧 혜택 확인", systemImage: "arrow.up.right.square").frame(maxWidth: .infinity)
                        }
                    }.buttonStyle(StudioButtonStyle())
                    TextField("모델 이름", text: $s.model).textFieldStyle(StudioFieldStyle())
                    Toggle("이 실행에서 유료 API 사용", isOn: $s.paidAPIEnabled).studioText(15)
                    Text("기본값은 꺼짐입니다. 켜도 바로 요청하지 않으며, API 실행 버튼을 눌렀을 때 비용이 발생합니다. 앱을 다시 열면 꺼집니다.").studioText(14)
                        .foregroundStyle(.secondary)
                    Toggle("자막·설정을 OpenAI로 전송하고 유료 API 사용에 동의", isOn: $s.consent).studioText(15)
                    Text("대상 구독의 API 혜택은 조직 연결·활성화가 필요합니다. 업그레이드만으로 이 앱의 연결이 확인되지는 않습니다.").studioText(14)
                        .foregroundStyle(.secondary)
                    Text("새 번역은 초벌 생성과 자동 검토를 순서대로 수행합니다. 검토에도 API 비용이 발생합니다.").studioText(14).foregroundStyle(
                        .secondary)
                    Text("키 입력은 연결 성공 확인을 뜻하지 않습니다. 실제 요청 때 계정 권한과 잔액을 확인합니다.").studioText(14).foregroundStyle(
                        .secondary)
                    if !s.connectionSaveError.isEmpty {
                        Text(s.connectionSaveError).studioText(14).foregroundStyle(.red)
                    }
                }.padding(24)
            }
        } footer: {
            Button("저장된 키 삭제") { s.forgetConnection() }.buttonStyle(.borderless).disabled(s.key.isEmpty)
            Spacer()
            Button("닫기") { showConnection = false }.keyboardShortcut(.cancelAction).buttonStyle(StudioButtonStyle())
            Button("완료") { if s.saveConnection() { showConnection = false } }.buttonStyle(
                StudioButtonStyle(primary: true))
        }.frame(width: 520, height: 660)
    }
}
