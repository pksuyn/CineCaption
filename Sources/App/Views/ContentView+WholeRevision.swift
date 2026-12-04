import SwiftUI
import AppKit
import UniformTypeIdentifiers

extension ContentView {
    var wholeRevisionView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: StudioDesign.sectionGap) {
                HStack {
                    Button("기준 한국어 SRT 불러오기") { s.loadKoreanBaseline() }
                    Button("음성으로 누락 대사만 찾기") { s.prepareMissingSpeech() }
                }.buttonStyle(StudioButtonStyle()).disabled(s.busy)
                Text("완성된 한국어 번역을 기준으로 같은 영화의 음성에서 누락 후보만 찾아요. 기준 번역은 다시 번역하지 않아요.")
                    .studioText(14).foregroundStyle(.secondary)
                missingSpeechView
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: StudioDesign.headingGap) {
                        Text("자막 다듬기").font(StudioDesign.sectionTitle)
                        Text("바꾸고 싶은 내용을 알려주세요. 수정안을 적용한 뒤 변경 전후를 비교할 수 있어요.").studioText(16).foregroundStyle(
                            .secondary)
                    }
                    HStack(spacing: 14) {
                        Text("추천").foregroundStyle(.secondary)
                        Button("말투·호칭") { wholeInput = VoiceConsistency.repairRequest }
                        Button("대사·타이밍") { wholeInput = CueAlignment.repairRequest }
                        Button("읽기 길이·화자") {
                            wholeInput =
                                "각 시간대의 의미와 감정을 유지하며 읽기 쉬운 길이로 간결하게 다듬어줘. 줄바꿈은 의미 단위를 우선하고 서로 다른 화자는 별도 줄로 구분해줘. 근거 없는 화자 추측이나 대사 이동은 하지 마."
                        }
                        Spacer(minLength: 0)
                    }.studioText(14).buttonStyle(.borderless).disabled(s.busy)
                    RequestTextEditor(text: $wholeInput, placeholder: "예: 인물 사이의 존댓말과 호칭을 일관되게 다듬어줘").disabled(s.busy)
                    HStack(spacing: 12) {
                        Button("AI로 수정하기") {
                            revisionHistoryIndex = -1
                            offlineRequest = wholeInput
                            offlineResponse = ""
                            offlineNotice = ""
                            offlineIDs = nil
                            showOffline = true
                        }.buttonStyle(StudioButtonStyle()).disabled(s.busy || s.project.captions.isEmpty)
                        Button("API로 수정하기") {
                            guard !s.project.captions.isEmpty else {
                                s.error = "먼저 수정할 자막을 불러와 주세요."
                                return
                            }
                            guard !wholeInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                                s.error = "바꾸고 싶은 내용을 입력하거나 추천 항목을 선택해 주세요."
                                return
                            }
                            guard !currentRequestFinished else {
                                s.error = "이 요청의 수정안이 이미 준비되어 있어요. 작업 결과에서 확인하고 적용하거나, 새로운 요청을 입력해 주세요."
                                return
                            }
                            if ready {
                                revisionHistoryIndex = -1
                                s.reviseAll(request: wholeInput)
                            } else {
                                showConnection = true
                            }
                        }.buttonStyle(StudioButtonStyle()).disabled(s.busy)
                        Spacer()
                    }
                }.studioCard()
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        Text("작업 결과").font(StudioDesign.sectionTitle)
                        Spacer()
                        Button("모든 작업 초기화") {
                            resetRequestIndex = nil
                            confirmResetRevision = true
                        }
                        .buttonStyle(StudioButtonStyle()).disabled(s.busy || revisionEntries.isEmpty)
                    }
                    ForEach(revisionEntries, id: \.index) { entry in
                        let draft = entry.draft
                        let revisionHistoryIndex = entry.index
                        VStack(alignment: .leading, spacing: 14) {
                            let changes = draft.changedItems
                            let changed = changes.count
                            let reviewed = Set(draft.processed).count
                            let remaining = max(0, (draft.captionCount ?? s.project.captions.count) - reviewed)
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text("요청 내용").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                                        .offset(y: -4)
                                    Spacer()
                                    if !draft.applied {
                                        Button("이어서 다듬기") {
                                            if entry.index >= 0 { s.project.resumeRevisionRequest(at: entry.index) }
                                            wholeInput = draft.request
                                            offlineRequest = draft.request
                                            offlineIDs = nil
                                            s.autosave(s.project)
                                            showResumeMethod = true
                                        }.buttonStyle(StudioButtonStyle(compact: true)).disabled(s.busy)
                                    }
                                    Button("요청 초기화") {
                                        resetRequestIndex = entry.index
                                        confirmResetRevision = true
                                    }
                                    .buttonStyle(StudioButtonStyle(compact: true)).disabled(s.busy)
                                    if draft.applied && !changes.isEmpty {
                                        Button("수정 전후 비교") {
                                            comparisonSelection = ComparisonSelection(draft: draft)
                                        }.buttonStyle(StudioButtonStyle(compact: true))
                                    }
                                }
                                Text(draft.request).font(.system(size: 17, weight: .semibold)).foregroundStyle(.primary)
                                    .textSelection(.enabled).offset(y: -4)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            Divider().padding(.vertical, 6)
                            VStack(alignment: .leading, spacing: 12) {
                                VStack(alignment: .leading, spacing: 12) {
                                    HStack(spacing: 8) {
                                        Text("결과").font(.system(size: 16, weight: .semibold))
                                        Button {
                                            showRevisionInfo.toggle()
                                        } label: {
                                            Image(systemName: "info.circle").font(.system(size: 16)).foregroundStyle(
                                                .secondary)
                                        }.buttonStyle(.plain).accessibilityLabel("적용 범위 안내")
                                            .popover(isPresented: $showRevisionInfo, arrowEdge: .bottom) {
                                                Text(
                                                    "이 결과는 위에 표시된 요청에 대한 검토 결과입니다. 검토하지 못한 대사는 적용 대상에서 제외되며 기존 번역을 유지합니다."
                                                )
                                                .studioText(14).multilineTextAlignment(.leading)
                                                .frame(width: 280, alignment: .leading).padding(16)
                                            }
                                    }
                                    HStack(spacing: 16) {
                                        Text("\(draft.applied ? "수정됨" : "수정 예정") \(changed)개").foregroundStyle(.blue)
                                        Text("번역 유지 \(max(0, reviewed-changed))개").foregroundStyle(
                                            StudioDesign.positive)
                                        Text("검토 못함 \(remaining)개").foregroundStyle(Color.orange)
                                    }
                                }.font(.system(size: 15, weight: .medium))
                                if !draft.applied && changed > 0 && revisionHistoryIndex == -1 {
                                    HStack {
                                        Button("수정안 적용 (\(changed)개 변경)") { s.applyAllRevisions() }.disabled(
                                            s.busy || draft.items.isEmpty)
                                        if !continuesSameRequest && draft.processed.count < s.project.captions.count {
                                            Button("남은 구간 재시도 / 이어하기") {
                                                if ready {
                                                    s.reviseAll(request: draft.request, resume: true)
                                                } else {
                                                    showConnection = true
                                                }
                                            }.disabled(s.busy)
                                        }
                                    }.padding(.top, 12)
                                }
                                if !draft.failures.isEmpty {
                                    DisclosureGroup("검토하지 못한 구간 · 상세 보기") {
                                        Text("응답의 화자 구분이나 형식 등을 확인하지 못한 구간이에요. 해당 구간의 기존 번역은 지우지 않았어요.").studioText(14)
                                            .foregroundStyle(.secondary)
                                        ForEach(Array(draft.failures.enumerated()), id: \.offset) { _, reason in
                                            Text(reason).studioText(14).foregroundStyle(.secondary).textSelection(
                                                .enabled)
                                        }
                                    }
                                }
                            }.studioText(14)
                        }.studioCard()
                    }
                    if revisionEntries.isEmpty {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("자막 다듬기 · 새 검토 대기").font(.system(size: 16, weight: .semibold))
                            Text(
                                s.project.captions.contains { $0.note.contains("음성 인식 추가안") }
                                    ? "누락 대사가 추가되어 대사 번호가 바뀌었어요. 이전 수정안은 초기화했지만, 이미 적용한 번역은 유지돼요."
                                    : "수정안을 만들면 이곳에서 결과를 확인할 수 있어요."
                            ).foregroundStyle(.secondary)
                        }
                    }
                }.studioCard()
            }.studioText(16).studioPage()
        }.frame(minHeight: 0, maxHeight: .infinity).background(StudioDesign.canvas)
    }
}
