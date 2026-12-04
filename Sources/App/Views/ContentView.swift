import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// Main window: sidebar steps and the screen for the current step.
struct ContentView: View {
    @ObservedObject var s: Studio
    @State var phase = 0
    @State var tab = 5
    @State var captionFilter = CaptionFilter.all
    @State var query = ""
    @State var chatInput = ""
    @State var wholeInput = ""
    @State var revisionHistoryIndex = -1
    @State var showRevisionInfo = false
    struct ComparisonSelection: Identifiable {
        let id = UUID()
        let draft: WholeRevision
    }
    @State var comparisonSelection: ComparisonSelection?
    @State var resetRequestIndex: Int? = nil
    var revisionEntries: [(index: Int, draft: WholeRevision)] {
        var entries: [(index: Int, draft: WholeRevision)] = []
        if let current = s.project.wholeRevision { entries.append((-1, current)) }
        entries += (s.project.wholeRevisionHistory ?? []).enumerated().reversed().map { ($0.offset, $0.element) }
        return entries
    }
    var displayedRevision: WholeRevision? {
        if revisionHistoryIndex >= 0, let history = s.project.wholeRevisionHistory,
            history.indices.contains(revisionHistoryIndex)
        {
            return history[revisionHistoryIndex]
        }
        return s.project.wholeRevision
    }
    @State var showConnection = false
    @State var showCaptionFilters = false
    @State var showChatPanel = false
    @State var showFilmAI = false
    @State var filmAIResponse = ""
    @State var filmAIMode = "영화 자료 조사"
    @State var filmAIIdentity = ""
    @State var filmAINotice = ""
    @State var showOffline = false
    @State var showResumeMethod = false
    @State var resumeMethod = ""
    @AppStorage("externalAIService") var externalAIService = "ChatGPT"
    var externalAIURL: URL {
        URL(
            string: externalAIService == "Claude"
                ? "https://claude.ai"
                : externalAIService == "Gemini" ? "https://gemini.google.com" : "https://chatgpt.com")!
    }
    @State var confirmResetRevision = false
    @State var confirmResetOffline = false
    func resetRevisionWork() {
        guard !s.busy else { return }
        if let index = resetRequestIndex {
            s.project.clearRevisionRequest(at: index)
        } else {
            s.project.clearAllRevisionWork()
        }
        if let index = resetRequestIndex, index >= 0 {
            s.autosave(s.project)
            resetRequestIndex = nil
            return
        }
        wholeInput = ""
        offlineRequest = ""
        offlineResponse = ""
        offlineNotice = ""
        offlineError = ""
        offlineIDs = nil
        revisionHistoryIndex = -1
        s.autosave(s.project)
        s.status = "자막 다듬기 작업을 초기화했어요. 새 요청은 처음부터 검토합니다."
    }
    @State var offlineRequest = ""
    @State var offlineResponse = ""
    @State var offlineNotice = ""
    @State var offlineError = ""
    @State var offlineIDs: [Int]?
    @State var offlineBatchSize = 0
    @State var showRangeOptions = false
    @State var nextBatchSize = 0
    @State var confirmRangeChange = false
    @State var showDiagnostics = false
    @State var showDirection = false
    @State var showMissingCandidates = false
    @State var showMissingCriteria = false
    @State var confirmUndoMissing = false
    @State var confirmResetSpeech = false
    @State var confirmFreshSpeech = false
    @State var confirmFreshSpeechInSheet = false
    struct ProcessDetail: Identifiable { var id: Int }
    @State var processDetail: ProcessDetail?
    let accent = StudioDesign.brand
    var ready: Bool { s.paidAPIEnabled && !s.busy && connectionConfigured }
    var connectionConfigured: Bool {
        s.consent && !s.key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !s.model.isEmpty
    }
    var researched: Bool { !s.project.research.isEmpty && s.project.researchIdentity == s.identity }
    var analyzed: Bool { !s.project.analysis.isEmpty && s.project.analysisSettings == s.settings }
    var continuesSameRequest: Bool { WholeEdit.shouldResume(s.project.wholeRevision, request: wholeInput) }
    var currentRequestFinished: Bool {
        !MissingSpeech.requested(wholeInput) && continuesSameRequest
            && (s.project.wholeRevision?.processed.count ?? 0) == s.project.captions.count
    }
    var complete: Bool { !s.project.captions.isEmpty && s.done == s.project.captions.count }
    var preparationReady: Bool {
        !s.project.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && s.project.name != "새 영화"
            && !s.project.captions.isEmpty && (s.mediaPath.isEmpty || s.project.audio != nil) && researched
    }
    var nextStep: Int { !researched ? 1 : (!analyzed ? 2 : 3) }
    var guidance: String {
        if s.busy { return "작업하고 있어요. 끝난 내용은 자동으로 저장돼요." }
        if s.project.captions.isEmpty { return "자막이나 영상·음성 하나만 있으면 시작할 수 있어요." }
        if complete && analyzed { return "번역을 마쳤어요. 자막을 확인하고 저장해 주세요." }
        if !ready { return "번역하려면 먼저 AI를 연결해 주세요." }
        if s.project.name.isEmpty { return "영화 제목을 알려주세요. 개봉 연도는 비워도 괜찮아요." }
        if !researched { return "영화의 배경과 인물을 먼저 알아볼게요." }
        if !analyzed { return "첨부한 자료로 이야기의 흐름과 인물의 말투를 살펴봐요." }
        return "번역할 준비가 됐어요. 아직 번역하지 않은 대사부터 이어가요."
    }
    var body: some View {
        GeometryReader { g in
            VStack(spacing: 0) {
                if s.busy {
                    activeWorkBanner.frame(height: 100)
                    Divider()
                }
                HStack(alignment: .top, spacing: 0) {
                    sidebar.frame(width: 220, height: max(0, g.size.height - (s.busy ? 101 : 53)))
                    Divider()
                    workspace.frame(
                        width: max(0, g.size.width - 221), height: max(0, g.size.height - (s.busy ? 101 : 53)))
                }.frame(
                    width: g.size.width, height: max(0, g.size.height - (s.busy ? 101 : 53)), alignment: .topLeading
                ).clipped()
                if !s.busy {
                    Divider()
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.circle").foregroundStyle(.secondary)
                        Text(s.status).studioText(14).lineLimit(2)
                        Spacer()
                    }.padding(.horizontal, 14).frame(height: 52)
                }
            }.frame(width: g.size.width, height: g.size.height, alignment: .topLeading)
        }
        .tint(StudioDesign.brand)
        .buttonStyle(StudioButtonStyle())
        .lineSpacing(StudioDesign.bodyLineSpacing)
        .safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    HStack(spacing: 8) {
                        Menu {
                            Button("새 영화 준비") {
                                if s.confirmReplace() {
                                    s.workingFile = nil
                                    s.project = Project()
                                    s.mediaPath = ""
                                    s.selection = nil
                                    s.status = "영화 정보와 자료를 추가해 주세요"
                                    s.progress = 0
                                    phase = 0
                                    tab = 5
                                }
                            }
                            Button("저장한 작업 열기") {
                                s.load(projectFile: true)
                                phase = complete ? 2 : 0
                                tab = complete ? 0 : 5
                            }
                            Button(s.workingFile == nil ? "작업 파일 저장…" : "지금 저장") { s.save() }
                            Button("다른 이름으로 저장…") { s.save(saveAs: true) }
                        } label: {
                            HStack(spacing: 6) {
                                Text("프로젝트")
                                Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
                            }.studioToolbarControl()
                        }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().disabled(s.busy)
                        Link(destination: externalAIURL) {
                            HStack(spacing: 8) {
                                Image(systemName: "arrow.up.right.square")
                                Text("\(externalAIService) 열기").fixedSize()
                            }.studioToolbarControl()
                        }.buttonStyle(.plain).help("선택한 AI 서비스를 브라우저에서 열기")
                        Menu {
                            Button("API 연결 설정") { showConnection = true }
                            Button("연결 진단") { showDiagnostics = true }
                        } label: {
                            HStack(spacing: 6) {
                                Text("설정")
                                Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
                            }.studioToolbarControl()
                        }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
                    }
                }.padding(16).background(StudioDesign.surface)
                Divider()
            }
        }
        .onAppear {
            phase = complete ? 2 : 0
            tab = complete ? 0 : 5
            s.inspectAudioTracks()
            if let draft = s.project.wholeRevision, !draft.applied { wholeInput = draft.request }
        }
        .onChange(of: s.mediaPath) { _, _ in s.inspectAudioTracks() }
        .onChange(of: s.speechCompletion) { _, _ in processDetail = ProcessDetail(id: 3) }
        .onChange(of: preparationReady) { _, value in
            if !value && phase == 1 {
                phase = 0
                tab = 5
            }
        }

        .sheet(item: $processDetail) { detail in
            modalLayout(detail.id == 1 ? "조사 자료·출처" : detail.id == 2 ? "번역 지침" : "음성 인식·시간 확인") {
                if detail.id == 1 { researchView } else if detail.id == 2 { analysisView } else { audioView }
            } footer: {
                Spacer()
                Button("닫기") { processDetail = nil }.keyboardShortcut(.cancelAction)
            }.frame(width: 780, height: 580)
                .confirmationDialog(
                    "음성을 처음부터 다시 인식할까요?", isPresented: $confirmFreshSpeechInSheet, titleVisibility: .visible
                ) {
                    Button("처음부터 다시 인식") {
                        processDetail = nil
                        s.recognizeSpeech(fresh: true)
                    }
                    Button("취소", role: .cancel) {}
                } message: {
                    Text("이전 인식 결과를 재사용하지 않아요. 새 인식이 완료되면 결과를 교체해요. 이미 추가한 자막과 번역은 유지돼요.")
                }
        }
        .confirmationDialog("자막 다듬기 작업을 초기화할까요?", isPresented: $confirmResetRevision, titleVisibility: .visible) {
            Button("작업 초기화") { resetRevisionWork() }
            Button("취소", role: .cancel) {}
        } message: {
            Text("요청·검토 진행률·대기 중인 답변을 초기화해요. 선택한 요청 기록도 삭제해요. 전체 초기화는 모든 요청 기록을 삭제해요. 현재 자막과 이미 적용한 수정은 유지해요.")
        }
        .sheet(item: $comparisonSelection) { selection in comparisonSheet(selection.draft) }
        .sheet(
            isPresented: $showResumeMethod,
            onDismiss: {
                let method = resumeMethod
                resumeMethod = ""
                if method == "ai" {
                    offlineResponse = ""
                    offlineNotice = ""
                    showOffline = true
                } else if method == "api" {
                    if ready { s.reviseAll(request: wholeInput, resume: true) } else { showConnection = true }
                }
            }
        ) { resumeMethodSheet }
        .sheet(isPresented: $showFilmAI) { filmAISheet }
        .sheet(isPresented: $showOffline) { offlineSheet }
        .sheet(isPresented: $showConnection) { connectionSheet.presentationCornerRadius(16) }
        .sheet(isPresented: $showDiagnostics) { diagnosticsSheet.presentationCornerRadius(16) }
        .confirmationDialog("추가한 누락 대사를 모두 되돌릴까요?", isPresented: $confirmUndoMissing, titleVisibility: .visible) {
            Button("누락 대사 추가 되돌리기", role: .destructive) { s.undoMissingSpeech() }
            Button("취소", role: .cancel) {}
        } message: {
            Text("추가한 대사와 그 번역은 제거돼요. 기존 자막과 수정 내용은 유지하고, 전체 맥락 분석은 다시 진행해요.")
        }
        .confirmationDialog("음성 인식 결과를 되돌릴까요?", isPresented: $confirmResetSpeech, titleVisibility: .visible) {
            Button("인식 결과 되돌리기", role: .destructive) { s.resetSpeechResult() }
            Button("취소", role: .cancel) {}
        } message: {
            Text("인식 결과와 남은 누락 후보를 비워요. 첨부 파일, 이미 추가한 자막과 번역, 적용한 자막 시간은 유지돼요.")
        }
        .confirmationDialog("음성을 처음부터 다시 인식할까요?", isPresented: $confirmFreshSpeech, titleVisibility: .visible) {
            Button("처음부터 다시 인식") { s.recognizeSpeech(fresh: true) }
            Button("취소", role: .cancel) {}
        } message: {
            Text("이전 인식 결과를 재사용하지 않아요. 새 인식이 완료되면 결과를 교체해요. 이미 추가한 자막과 번역은 유지돼요.")
        }
        .alert("작업 안내", isPresented: Binding(get: { !s.error.isEmpty }, set: { if !$0 { s.error = "" } })) {
            Button("확인") { s.error = "" }
        } message: {
            Text(s.error)
        }
    }
    var sidebar: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(spacing: 10) {
                if let url = Bundle.main.url(forResource: "SidebarLogo", withExtension: "png"),
                    let icon = NSImage(contentsOf: url)
                {
                    Image(nsImage: icon).resizable().scaledToFit().frame(width: 32, height: 32)
                }
                Text("CineCaption").font(.system(size: 20, weight: .bold))
            }
            Text(s.project.name).font(.system(size: 16, weight: .medium)).lineLimit(2)
            VStack(spacing: 8) {
                stageButton(0, title: "영화 준비하기", detail: "영화와 자료를 알려주세요", symbol: "folder")
                stageButton(1, title: "번역하기", detail: "맥락에 맞게 번역해요", symbol: "text.bubble")
                stageButton(2, title: "자막 저장하기", detail: "자막을 다듬고 저장해요", symbol: "checkmark.circle")
            }
            Spacer()
            VStack(alignment: .leading, spacing: 8) {
                if let file = s.workingFile {
                    Label(file.lastPathComponent, systemImage: "doc.text").font(.system(size: 13, weight: .medium))
                        .lineLimit(2).help(file.path)
                    Text(s.saveNotice).studioText(12).foregroundStyle(.secondary)
                } else {
                    Button {
                        s.save()
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Label("작업 파일 저장", systemImage: "square.and.arrow.down").font(
                                .system(size: 16, weight: .semibold))
                            Text("미저장 · 이름과 위치 선택").studioText(13).foregroundStyle(.secondary)
                        }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(
                            .vertical, 18
                        )
                        .background(
                            StudioDesign.surface, in: RoundedRectangle(cornerRadius: StudioDesign.controlRadius)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: StudioDesign.controlRadius).stroke(
                                StudioDesign.border, lineWidth: 1)
                        )
                        .foregroundStyle(Color.primary).contentShape(Rectangle())
                    }.buttonStyle(.plain).disabled(s.busy).opacity(s.busy ? 0.45 : 1)
                    if s.saveNotice.contains("실패") { Text(s.saveNotice).studioText(12).foregroundStyle(.red) }
                }
            }
        }.padding(16).frame(maxHeight: .infinity).background(StudioDesign.subtle)
    }
    func stageButton(_ number: Int, title: String, detail: String, symbol: String) -> some View {
        Button {
            phase = number
            tab = number == 0 ? 5 : number == 1 ? 6 : 0
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Label("\(number+1). \(title)", systemImage: symbol).font(.system(size: 16, weight: .semibold))
                Text(
                    number == 1 && !preparationReady
                        ? "자료 준비를 먼저 마쳐주세요" : number == 2 && !complete ? "번역을 마치면 열려요" : detail
                ).studioText(13).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.vertical, 12)
                .background(
                    phase == number ? StudioDesign.brand.opacity(0.10) : Color.clear,
                    in: RoundedRectangle(cornerRadius: StudioDesign.controlRadius)
                )
                .foregroundStyle(phase == number ? StudioDesign.brand : Color.primary)
                .contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(number == 1 ? !preparationReady : number == 2 ? !complete : false)
            .opacity((number == 1 && !preparationReady) || (number == 2 && !complete) ? 0.45 : 1)
    }
    func startNext() { if nextStep == 1 { s.research() } else if nextStep == 2 { s.analyze() } else { s.translate() } }
    var workspace: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 8) {
                    Text(phase == 0 ? "어떤 영화를 번역할까요?" : phase == 1 ? "영화를 이해하고 번역해요" : "자막을 확인해 주세요").font(
                        .system(size: 26, weight: .bold))
                    Text(
                        phase == 0
                            ? "영화 제목을 적고, 가지고 있는 자료를 넣어주세요."
                            : phase == 1 ? "대사와 시간을 확인하고, 영화의 맥락에 맞게 번역해요." : "어색한 대사는 다듬고, 완성한 자막은 저장해요."
                    ).studioText(15).foregroundStyle(.secondary)
                    if phase == 2 && (tab == 0 || tab == 3) { reviewNavigation.padding(.top, 12) }
                }
                Spacer()

            }.padding(24)
            Divider()
            if let issue = s.accountIssue { accountReviewBanner(issue) }
            if phase == 0 {
                preparationView
            } else if phase == 1 {
                processingView
            } else if tab == 1 {
                researchView
            } else if tab == 2 {
                analysisView
            } else if tab == 3 {
                wholeRevisionView
            } else {
                translationView
            }
            if !s.busy && phase != 1 {
                Divider()
                stageActionBar
            }
        }.frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top).background(
            StudioDesign.surface)
    }
    var activeWorkBanner: some View {
        HStack(spacing: 20) {
            ProgressView().controlSize(.regular)
            VStack(alignment: .leading, spacing: 8) {
                Text(s.status).font(.system(size: 17, weight: .semibold)).lineLimit(2)
                if s.status.contains("음성 인식") {
                    Text("다른 곳을 보고 있어도 계속 진행돼요. 끝나면 알려드릴게요.").studioText(14).foregroundStyle(.secondary)
                } else {
                    ProgressView(value: s.progress).frame(maxWidth: 520)
                }
            }
            Spacer(minLength: 12)
            Button("중지") { s.job?.cancel() }
        }.padding(.horizontal, 24).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(StudioDesign.brand.opacity(0.08))
            .accessibilityElement(children: .contain)
    }
}
