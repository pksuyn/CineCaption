import SwiftUI
import AppKit
import UniformTypeIdentifiers

extension ContentView {
    var processingView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: StudioDesign.sectionGap) {
                missingSpeechView
                VStack(alignment: .leading, spacing: 20) {
                    processStep("2", title: "전체 맥락 분석", detail: "자료를 비교하고, 인물 관계에 맞는 말투를 정해요.", finished: analyzed)
                    processStep(
                        "3", title: "한국어 번역과 자동 점검", detail: "번역하면서 대사의 위치와 길이, 화자와 높임말도 살펴봐요.", finished: complete)
                    if !complete {
                        VStack(alignment: .center, spacing: 12) {
                            Button {
                                offlineRequest =
                                    s.project.offlineExchange?.request ?? "원문을 자연스러운 한국어 영화 자막으로 번역해줘. 기존 번역은 유지해줘."
                                offlineIDs = nil
                                showOffline = true
                            } label: {
                                Text("AI로 번역하기")
                                    .font(.system(size: 18, weight: .semibold))
                                    .frame(maxWidth: .infinity, minHeight: 32)
                            }
                            .buttonStyle(StudioButtonStyle(primary: true)).disabled(
                                s.busy || s.project.captions.isEmpty)
                            Button("API로 번역하기") { if ready { startNext() } else { showConnection = true } }
                                .buttonStyle(StudioButtonStyle()).disabled(s.busy || s.project.captions.isEmpty)
                            Text(
                                s.missingReviewNeeded && (s.project.missingSpeechDraft?.selected.isEmpty ?? true)
                                    ? "위에서 누락 후보를 먼저 확인해 주세요." : "요청을 복사해 AI 답변을 가져오거나, API로 번역할 수 있어요."
                            )
                            .studioText(14).foregroundStyle(.secondary)
                        }.padding(.top, 12)
                    }
                }.studioCard()
                if complete {
                    Button("자막 확인하러 가기") {
                        phase = 2
                        tab = 0
                    }
                    .buttonStyle(StudioButtonStyle(primary: true)).disabled(s.busy)
                }
            }.studioText(16).studioPage()
        }.background(StudioDesign.canvas)
            .onAppear { s.refreshMissingSpeech() }
            .onChange(of: s.busy) { _, busy in if !busy { s.refreshMissingSpeech() } }
    }
    var stageActionBar: some View {
        HStack(spacing: 20) {
            Text(
                phase == 2
                    ? "확인한 자막을 한국어 SRT 파일로 저장해요."
                    : phase == 0
                        ? (!s.mediaPath.isEmpty && s.project.audio == nil
                            ? "첨부한 영상·음성의 음성 인식을 먼저 마쳐주세요."
                            : !researched ? "영화 정보에서 자료 조사를 먼저 마쳐주세요." : "자료 준비가 끝났어요. 다음 단계에서 번역을 시작해 주세요.") : guidance
            ).studioText(14).foregroundStyle(.secondary).lineLimit(2)
            Spacer(minLength: 12)
            if phase == 2 {
                Button("한국어 자막 저장하기") { s.save(srt: true) }.buttonStyle(StudioButtonStyle(primary: true)).disabled(
                    !complete || s.busy)
            } else if phase == 0 && s.busy {
                Text("자료를 준비하고 있어요…").foregroundStyle(.secondary)
            } else if phase == 0 {
                Button("번역하러 가기") {
                    phase = 1
                    tab = 6
                }.buttonStyle(StudioButtonStyle(primary: true)).controlSize(.large).disabled(
                    s.busy || s.project.captions.isEmpty)
            } else if s.busy {
                Text("작업 중…").foregroundStyle(.secondary)
            } else if !s.mediaPath.isEmpty && s.project.audio == nil {
                Button("자료 준비 마치기") {
                    phase = 0
                    tab = 5
                }.buttonStyle(StudioButtonStyle(primary: true)).controlSize(.large)
            } else if complete && analyzed {
                Button("자막 확인하러 가기") {
                    phase = 2
                    tab = 0
                }.buttonStyle(StudioButtonStyle(primary: true)).controlSize(.large)
            } else if s.project.captions.isEmpty {
                Button("자료 첨부하기") {
                    phase = 0
                    tab = 5
                }.buttonStyle(StudioButtonStyle(primary: true))
            } else if !ready {
                Button("AI로 번역하기") {
                    offlineRequest = s.project.offlineExchange?.request ?? "원문을 자연스러운 한국어 영화 자막으로 번역해줘. 기존 번역은 유지해줘."
                    offlineIDs = nil
                    showOffline = true
                }.buttonStyle(StudioButtonStyle())
            } else {
                Button(nextStep == 1 ? "자료 조사 시작" : nextStep == 2 ? "전체 맥락 분석 시작" : "번역 시작 / 이어하기") { startNext() }
                    .buttonStyle(StudioButtonStyle(primary: true)).controlSize(.large).disabled(s.project.name.isEmpty)
            }
        }.padding(.horizontal, 24).padding(.vertical, 18).frame(maxWidth: .infinity).background(StudioDesign.surface)
    }
    func processStep(_ n: String, title: String, detail: String, finished: Bool) -> some View {
        HStack(alignment: .top, spacing: 20) {
            ZStack(alignment: .top) {
                if n == "2" {
                    Rectangle().fill(
                        LinearGradient(
                            colors: [
                                finished ? StudioDesign.positive.opacity(0.6) : StudioDesign.brand.opacity(0.35),
                                complete ? StudioDesign.positive.opacity(0.6) : StudioDesign.brand.opacity(0.35),
                            ], startPoint: .top, endPoint: .bottom)
                    ).frame(width: 3)
                        .padding(.top, 38).padding(.bottom, -24)
                }
                Group {
                    if finished {
                        Image(systemName: "checkmark").accessibilityLabel("완료")
                    } else {
                        Image(systemName: n == "2" ? "text.magnifyingglass" : "character.bubble")
                    }
                }.font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(finished ? StudioDesign.positive : StudioDesign.brand)
                    .frame(width: 40, height: 40)
                    .background(StudioDesign.surface, in: Circle())
                    .overlay(
                        Circle().stroke(
                            finished ? StudioDesign.positive.opacity(0.6) : StudioDesign.brand.opacity(0.35),
                            lineWidth: 1.5))
            }.frame(width: 40).offset(y: -2)
            VStack(alignment: .leading, spacing: StudioDesign.headingGap) {
                HStack(alignment: .center) {
                    Text(title).font(StudioDesign.sectionTitle)
                    if !finished {
                        let active =
                            s.busy
                            && ((n == "2" && s.translationStage == "analysis")
                                || (n == "3" && s.translationStage == "translation"))
                        Text(active ? "진행 중" : "대기 중")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(active ? StudioDesign.brand : Color.secondary)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(active ? StudioDesign.brand.opacity(0.08) : StudioDesign.subtle, in: Capsule())
                            .fixedSize()
                    }
                    Spacer(minLength: 16)

                }
                Text(detail).foregroundStyle(.secondary)
                if n == "3" && s.done > 0 {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("번역한 대사").font(.system(size: 15, weight: .semibold))
                            Spacer()
                            Text("\(s.done) / \(s.project.captions.count)").monospacedDigit().foregroundStyle(
                                .secondary)
                        }
                        ProgressView(value: Double(s.done), total: Double(max(1, s.project.captions.count)))
                    }.padding(.top, 16)
                }
                if finished {
                    if n == "3" {
                        Text("번역을 마쳤어요.").studioText(14).foregroundStyle(.secondary).padding(.top, 16)
                    } else {
                        Button(n == "1" ? "조사 결과 보기" : "번역 지침 보기") {
                            processDetail = ProcessDetail(id: n == "1" ? 1 : 2)
                        }.padding(.top, 16)
                    }
                }
            }.padding(.bottom, n == "2" ? 16 : 0)

        }.fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
    func fileCard(reference: Bool) -> some View {
        let name = reference ? s.project.referenceName : s.project.sourceName
        let count = reference ? (s.project.reference?.count ?? 0) : s.project.captions.count
        let color = reference ? Color.purple : Color.blue
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Label(reference ? "비교 자막" : "기준 자막", systemImage: reference ? "doc.on.doc" : "doc.text").font(
                    .system(size: 14).bold()
                ).foregroundStyle(color)
                Spacer(minLength: 0)
                Button(count == 0 ? "추가" : (!reference && name == nil ? "파일명 연결" : "변경")) {
                    if reference {
                        s.loadReference()
                    } else if count > 0 && name == nil {
                        s.attachSourceName()
                    } else {
                        s.load()
                    }
                }.studioText(14).disabled(s.busy)
            }
            Text(
                name
                    ?? (count == 0
                        ? (reference ? "다른 언어 SRT 추가 (선택)" : "번역할 SRT 파일 · 영상만 있어도 가능") : "이전 작업 · 원본 파일명 미기록")
            )
            .font(.system(size: 15).weight(.medium)).lineLimit(1).truncationMode(.middle).help(
                name ?? "이전 버전은 기준 파일명을 저장하지 않았습니다. 파일명 연결로 원본을 확인할 수 있습니다.")
            Text(reference ? "\(count)개 대사 · 의미 비교에 사용" : "\(count)개 대사 · 최종 SRT 시간 기준").studioText(13).foregroundStyle(
                .secondary)
        }.padding(10).frame(maxWidth: .infinity, alignment: .leading).background(
            color.opacity(0.045), in: RoundedRectangle(cornerRadius: 10)
        ).overlay(RoundedRectangle(cornerRadius: 10).stroke(color.opacity(0.15)))
    }
    func completionLabel(_ title: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.circle.fill")
            Text(title)
        }.studioText(14).foregroundStyle(StudioDesign.positive)
    }
    func timingActions(_ audio: AudioWorkspace, showDetails: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Text("자막 시간 보정").font(.system(size: 15, weight: .semibold))
                if !audio.proposals.isEmpty {
                    Text(audio.applied ? "적용 완료" : "미적용")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(audio.applied ? StudioDesign.positive : Color.secondary)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(StudioDesign.subtle, in: Capsule())
                }
            }
            Text(
                audio.proposals.isEmpty
                    ? "현재 자막 시간을 유지해요." : "대사 \(audio.proposals.count)개의 시간을 \(audio.applied ? "보정했어요." : "보정할 수 있어요.")"
            )
            .studioText(14).foregroundStyle(.secondary)
            if !audio.proposals.isEmpty {
                HStack(spacing: 12) {
                    if showDetails && !audio.proposals.isEmpty {
                        Button("변경 시간 보기") { processDetail = ProcessDetail(id: 3) }
                            .buttonStyle(StudioButtonStyle())
                    }
                    if !audio.proposals.isEmpty {
                        Button(audio.applied ? "원래 시간으로 되돌리기" : "시간 보정 적용") { s.applyAudioTiming(undo: audio.applied) }
                            .buttonStyle(StudioButtonStyle(tinted: !audio.applied)).disabled(s.busy)
                    }
                }.padding(.top, 14)
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    var audioView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if let audio = s.project.audio {
                    timingActions(audio).studioCard()
                    if !audio.proposals.isEmpty {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("변경 전후 시간").font(StudioDesign.sectionTitle)
                            Text("같은 대사라고 판단한 구간만 제안해요. 잘못 인식한 대사가 있는지 확인해 주세요.").studioText(14).foregroundStyle(
                                .secondary)
                            LazyVStack(alignment: .leading, spacing: 16) {
                                ForEach(audio.proposals) { p in
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text(p.source)
                                        Text("기존  " + p.before).font(.system(size: 13, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                        Text("보정  " + p.after).font(.system(size: 13, design: .monospaced))
                                            .foregroundStyle(StudioDesign.brand)
                                    }.frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled)
                                    Divider()
                                }
                            }
                        }.studioCard()
                    }
                }
                VStack(alignment: .leading, spacing: 16) {
                    Text("음성 인식 설정").font(StudioDesign.sectionTitle)
                    Text(
                        s.mediaPath.isEmpty
                            ? (s.project.audio?.speech.name ?? "준비 단계에서 영상·음성을 첨부해 주세요.")
                            : URL(fileURLWithPath: s.mediaPath).lastPathComponent
                    ).font(.headline)
                    audioLanguagePicker
                    audioPrecisionPicker
                    audioTrackPicker
                    Text("음성 인식은 이 컴퓨터에서 진행해요. 같은 파일과 설정이면 멈춘 곳부터 이어서 인식해요.").studioText(14).foregroundStyle(.secondary)
                    Button(s.project.audio == nil ? "음성 인식하기" : "처음부터 다시 인식") {
                        if s.project.audio == nil { s.recognizeSpeech() } else { confirmFreshSpeechInSheet = true }
                    }
                    .buttonStyle(StudioButtonStyle()).disabled(s.busy || s.mediaPath.isEmpty)
                }.studioCard()
            }.studioText(16).padding(20).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    var researchView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("영화를 이해하기 위한 자료").font(.title3.bold())
                    Spacer()
                    Button("다시 조사") { if ready { s.research() } else { showConnection = true } }.disabled(
                        s.busy || s.project.name.isEmpty)
                }
                Text(
                    (try? AttributedString(
                        markdown: s.project.research.isEmpty
                            ? "왼쪽에서 자료 조사를 시작하세요. 작품 배경과 인물 정보, 참고 출처를 여기에 정리합니다." : s.project.research,
                        options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
                        ?? AttributedString(s.project.research)
                ).textSelection(.enabled)
                ForEach(s.project.sources, id: \.url) { source in
                    if let url = URL(string: source.url) { Link(source.title, destination: url).studioText(15) }
                }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(20)
        }.frame(minHeight: 0, maxHeight: .infinity)
    }
    var analysisView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("전체 번역 지침").font(.title3.bold())
                Spacer()
                Button("다시 분석") { if ready { s.analyze() } else { showConnection = true } }.disabled(
                    s.busy || !researched || s.project.captions.isEmpty)
            }
            Text("낯선 표현은 쉬운 한국어로 의역하고, 필요한 짧은 설명은 괄호로 자막에 함께 저장합니다. 지침을 직접 수정할 수 있습니다.").studioText(14).foregroundStyle(
                .secondary)
            if s.busy {
                ScrollView {
                    Text(s.project.analysis.isEmpty ? "번역 지침을 작성하고 있어요." : s.project.analysis)
                        .studioText(16).textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(8)
                }.frame(minHeight: 0, maxHeight: .infinity)
            } else {
                TextEditor(text: $s.project.analysis).studioText(16).padding(8).frame(
                    minHeight: 0, maxHeight: .infinity)
            }
        }.padding(16)
    }
}
