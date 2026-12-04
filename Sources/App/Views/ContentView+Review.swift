import SwiftUI
import AppKit
import UniformTypeIdentifiers

extension ContentView {
    var reviewNavigation: some View {
        HStack(spacing: 4) {
            reviewTab("대사 점검", value: 0)
            reviewTab("전체 수정", value: 3)
        }.padding(4).background(StudioDesign.subtle, in: RoundedRectangle(cornerRadius: 12))
    }
    func reviewTab(_ title: String, value: Int) -> some View {
        Button {
            tab = value
        } label: {
            Text(title).font(.system(size: 15, weight: .semibold))
                .padding(.horizontal, 18).padding(.vertical, 10)
                .foregroundStyle(Color.primary)
                .background(tab == value ? StudioDesign.surface : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(tab == value ? .isSelected : [])
    }
    var translationView: some View {
        GeometryReader { geometry in
            let compact = geometry.size.width < 1100
            HStack(alignment: .top, spacing: 24) {
                VStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("대사 목록").font(.system(size: 16, weight: .semibold)).frame(
                                height: 32, alignment: .center)
                            Spacer()
                            Button {
                                showCaptionFilters.toggle()
                            } label: {
                                HStack {
                                    Text(captionFilter.rawValue)
                                        .lineLimit(1).minimumScaleFactor(0.8)
                                    Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold))
                                }.foregroundStyle(.primary).padding(.horizontal, 12).padding(.vertical, 9)
                                    .background(StudioDesign.buttonNeutral, in: RoundedRectangle(cornerRadius: 8))
                                    .contentShape(Rectangle())
                            }.buttonStyle(.plain).studioText(14)
                                .accessibilityLabel("대사 목록 필터")
                                .popover(isPresented: $showCaptionFilters, arrowEdge: .bottom) {
                                    VStack(spacing: 4) {
                                        ForEach(CaptionFilter.allCases, id: \.self) { filter in
                                            Button {
                                                captionFilter = filter
                                                showCaptionFilters = false
                                            } label: {
                                                HStack {
                                                    Text(filter.rawValue)
                                                    Spacer()
                                                    if captionFilter == filter { Image(systemName: "checkmark") }
                                                }.foregroundStyle(.primary).padding(10).contentShape(Rectangle())
                                            }.buttonStyle(.plain)
                                        }
                                    }.padding(6).frame(width: 260)
                                }
                        }
                        TextField("대사 검색", text: $query).textFieldStyle(StudioFieldStyle())
                    }.padding(16)
                    Divider()
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(
                                s.project.captions.filter {
                                    captionFilter.matches($0)
                                        && (query.isEmpty || $0.source.localizedCaseInsensitiveContains(query)
                                            || $0.translation.localizedCaseInsensitiveContains(query))
                                }
                            ) { c in
                                Button {
                                    s.selection = c.id
                                } label: {
                                    VStack(alignment: .leading, spacing: 8) {
                                        HStack {
                                            Text("#\(c.number)").font(.system(size: 14, weight: .bold))
                                            Spacer()
                                            if !c.note.isEmpty || !SRT.warning(c).isEmpty {
                                                Image(systemName: "exclamationmark.circle.fill").foregroundStyle(
                                                    .orange)
                                            }
                                        }
                                        Text(c.translation.isEmpty ? c.source : KoreanPunctuation.clean(c.translation))
                                            .studioText(15).lineLimit(3)
                                    }.frame(maxWidth: .infinity, alignment: .leading).padding(16)
                                        .background(
                                            s.selection == c.id ? StudioDesign.brand.opacity(0.10) : Color.clear,
                                            in: RoundedRectangle(cornerRadius: StudioDesign.controlRadius)
                                        )
                                        .foregroundStyle(s.selection == c.id ? StudioDesign.brand : Color.primary)
                                        .contentShape(RoundedRectangle(cornerRadius: StudioDesign.controlRadius))
                                }.buttonStyle(.plain).accessibilityAddTraits(s.selection == c.id ? .isSelected : [])
                            }
                        }.padding(12)
                    }.frame(minHeight: 0, maxHeight: .infinity)
                }.frame(width: 320).frame(maxHeight: .infinity).background(StudioDesign.surface)
                    .clipShape(RoundedRectangle(cornerRadius: StudioDesign.cardRadius))
                    .overlay(
                        RoundedRectangle(cornerRadius: StudioDesign.cardRadius).stroke(StudioDesign.border.opacity(0.5))
                    )
                VStack(spacing: 0) {
                    HStack(alignment: .top, spacing: 24) {
                        editor(compact: compact).frame(
                            maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading
                        ).clipped()

                    }
                }
            }.frame(minHeight: 0, maxHeight: .infinity).padding(24).background(StudioDesign.canvas)
                .overlay(alignment: .bottomTrailing) {
                    if let id = s.selection, s.project.captions.indices.contains(id) {
                        VStack(alignment: .trailing, spacing: 12) {
                            if showChatPanel {
                                chatPanel(id: id)
                                    .frame(
                                        width: min(420, geometry.size.width - 48),
                                        height: max(200, min(700, geometry.size.height - 110))
                                    )
                                    .background(StudioDesign.surface, in: RoundedRectangle(cornerRadius: 20))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 20).stroke(StudioDesign.border.opacity(0.5))
                                    )
                                    .shadow(color: .black.opacity(0.12), radius: 16, y: 6)
                            }
                            Button {
                                showChatPanel.toggle()
                            } label: {
                                Image(systemName: showChatPanel ? "chevron.down" : "bubble.left")
                                    .font(.system(size: 21, weight: .semibold)).foregroundStyle(.white)
                                    .frame(width: 54, height: 54).background(StudioDesign.brand, in: Circle())
                                    .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
                            }.buttonStyle(.plain).accessibilityLabel(showChatPanel ? "채팅창 접기" : "채팅으로 수정 열기")
                        }.padding(24)
                    }
                }
        }
    }
    @ViewBuilder func editor(compact: Bool) -> some View {
        if let id = s.selection, s.project.captions.indices.contains(id) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        HStack(alignment: .center, spacing: 12) {
                            Text("대사 \(s.project.captions[id].number)").font(.system(size: 16, weight: .semibold))
                            Text(s.project.captions[id].timing).font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(Color.black.opacity(0.6)).lineLimit(1).minimumScaleFactor(0.8).padding(
                                    .horizontal, 8
                                ).padding(.vertical, 4).background(Color.white, in: RoundedRectangle(cornerRadius: 6))
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(StudioDesign.border.opacity(0.5)))
                        }.frame(height: 32, alignment: .center).padding(.top, 16).padding(.bottom, -12).id("editorTop")
                        if !s.project.captions[id].note.isEmpty || !SRT.warning(s.project.captions[id]).isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Label("검토 메모", systemImage: "exclamationmark.circle").font(.system(size: 15).bold())
                                if !s.project.captions[id].note.isEmpty {
                                    Text(s.project.captions[id].note).studioText(15).textSelection(.enabled)
                                }
                                if !SRT.warning(s.project.captions[id]).isEmpty {
                                    Text(SRT.warning(s.project.captions[id])).studioText(14)
                                }
                            }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(
                                Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                        }
                        VStack(alignment: .leading, spacing: 16) {
                            Text("자막").font(StudioDesign.sectionTitle)
                            (compact
                                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 20))
                                : AnyLayout(HStackLayout(alignment: .top, spacing: 24))) {
                                    captionPanel(
                                        title: "기준 자막", file: s.project.sourceName ?? "",
                                        text: s.project.captions[id].source, color: .blue)
                                    if !s.project.comparisonFiles.isEmpty {
                                        if !compact { Rectangle().fill(StudioDesign.border).frame(width: 1) }
                                        VStack(alignment: .leading, spacing: 20) {
                                            ForEach(s.project.comparisonFiles) { file in
                                                let matches = Bilingual.matches(
                                                    [s.project.captions[id]], in: file.captions)
                                                captionPanel(
                                                    title: "비교 자막", file: file.name,
                                                    text: matches.isEmpty
                                                        ? "같은 시간대 대사가 없어요."
                                                        : matches.map(\.source).joined(separator: "\n"), color: .purple)
                                            }
                                        }.frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                }.fixedSize(horizontal: false, vertical: true)
                        }.studioCard()
                        VStack(alignment: .leading, spacing: 16) {
                            Text("한국어 번역").font(StudioDesign.sectionTitle)
                            if s.project.captions[id].translation.isEmpty {
                                Text("번역한 대사가 여기에 보여요. 직접 적어도 돼요.").studioText(14).foregroundStyle(.secondary)
                            }
                            SubtitleTranslationEditor(text: $s.project.captions[id].translation).id(id).disabled(s.busy)
                        }.studioCard()

                        if compact { chatPanel(id: id).studioCard() }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.scrollIndicators(.visible).clipped().onAppear { proxy.scrollTo("editorTop", anchor: .top) }.onChange(
                    of: s.selection
                ) { _, _ in
                    chatInput = ""
                    proxy.scrollTo("editorTop", anchor: .top)
                }
            }
        } else {
            VStack(spacing: 12) {
                Image(systemName: "captions.bubble").font(.system(size: 40)).foregroundStyle(.blue)
                Text("확인할 대사를 골라주세요").font(.system(size: 16, weight: .semibold))
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
    func chatPanel(id: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: StudioDesign.headingGap) {
                Text("채팅으로 수정").font(StudioDesign.sectionTitle)
            }.padding(18)
            Divider()
            ScrollView {
                VStack(spacing: 14) {
                    ForEach(s.project.captions[id].chat ?? []) { message in
                        HStack {
                            if message.role == "user" { Spacer(minLength: 28) }
                            VStack(alignment: .leading, spacing: 8) {
                                Text(message.role == "user" ? "나" : "CineCaption").font(.system(size: 14).bold())
                                    .foregroundStyle(message.role == "user" ? .blue : .secondary)
                                Text(message.message).studioText(15).textSelection(.enabled)
                                if let proposal = message.proposal {
                                    Divider().padding(.vertical, 4)
                                    Text("수정안").font(.system(size: 14).bold())
                                    Text(SubtitleLayout.format(proposal)).studioText(16).textSelection(.enabled)
                                    if message.applied == true {
                                        Text("적용됨").studioText(14).foregroundStyle(StudioDesign.positive).padding(
                                            .top, 6)
                                    } else {
                                        Button("이 수정안 적용") { s.applyChat(id: id, messageID: message.id) }.disabled(
                                            s.busy || message.base != s.project.captions[id].translation)
                                        if message.base != s.project.captions[id].translation {
                                            Text("번역이 바뀌었습니다. 현재 번역으로 다시 요청하세요.").studioText(14).foregroundStyle(
                                                .secondary)
                                        }
                                    }
                                }
                            }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    message.role == "user" ? Color.blue.opacity(0.06) : Color.gray.opacity(0.06),
                                    in: ChatBubbleShape(outgoing: message.role == "user"))
                            if message.role != "user" { Spacer(minLength: 16) }
                        }
                    }
                }.padding(16)
            }.frame(maxHeight: .infinity)
            Divider()
            VStack(spacing: 10) {
                RequestTextEditor(text: $chatInput, placeholder: "예: 이 표현이 어색해. 더 자연스럽게 바꿔줘", height: 80).disabled(
                    s.busy)
                VStack(alignment: .leading, spacing: 12) {
                    Button {
                        offlineRequest = chatInput
                        offlineIDs = [id]
                        showOffline = true
                    } label: {
                        Text("AI로 수정하기").frame(maxWidth: .infinity)
                    }.buttonStyle(StudioButtonStyle()).disabled(
                        s.busy || chatInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }.padding(14)
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
    func captionPanel(title: String, file: String, text: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.system(size: 16, weight: .semibold))
            if !file.isEmpty { Text(file).studioText(12).foregroundStyle(.secondary).lineLimit(2) }
            Text(text).studioText(16).textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    @ViewBuilder var missingSpeechView: some View {
        let addedCount = MissingSpeech.addedIDs(s.project).count
        let hasCandidates = s.project.missingSpeechDraft.map { !$0.applied && !$0.candidates.isEmpty } ?? false
        let excluded = s.project.missingSpeechDraft?.excluded ?? []
        if addedCount > 0 || hasCandidates || !excluded.isEmpty {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: StudioDesign.headingGap) {
                    HStack(spacing: 10) {
                        Text("기존 번역 유지 · 누락 대사 보완").font(StudioDesign.sectionTitle)
                        if addedCount > 0 {
                            completionLabel("\(addedCount)개 추가 완료")
                            Button {
                                confirmUndoMissing = true
                            } label: {
                                Image(systemName: "arrow.uturn.backward").font(.system(size: 14, weight: .medium))
                                    .frame(width: 28, height: 28).contentShape(Rectangle())
                            }.buttonStyle(.plain).foregroundStyle(.secondary).disabled(s.busy)
                                .help("추가한 누락 대사 되돌리기").accessibilityLabel("추가한 누락 대사 되돌리기")
                        } else if !s.missingReviewNeeded {
                            completionLabel("확인 완료")
                        }
                    }
                    if addedCount > 0 {
                        Text("기존 번역은 유지하고 추가한 대사만 보완해요.").studioText(16).foregroundStyle(.secondary)
                    }
                }
                if !excluded.isEmpty {
                    DisclosureGroup("잡음 의심 \(excluded.count)개 · 제외 이유 보기") {
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 12) {
                                ForEach(excluded) { cue in
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(cue.timing).font(.caption.monospaced())
                                        Text(cue.source).lineLimit(4).textSelection(.enabled)
                                        Text(cue.note).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }.frame(height: 180)
                    }
                }
                if s.missingReviewNeeded {
                    Text("영상에서 실제로 빠진 대사인지 확인한 후보만 선택해 주세요. 완성된 한국어 자막을 기준으로 후보만 번역하고, 결과를 검토한 뒤 추가해요.").studioText(14)
                        .foregroundStyle(.secondary)
                    if s.project.missingSpeechDraft?.selected.isEmpty == true {
                        Button("추가할 대사 없음") { s.confirmNoMissingSpeech() }.disabled(s.busy)
                    }
                }
                if let draft = s.project.missingSpeechDraft, !draft.applied, !draft.candidates.isEmpty {
                    HStack(spacing: 8) {
                        Button {
                            showMissingCandidates.toggle()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).frame(
                                    width: 16, height: 16
                                ).rotationEffect(.degrees(showMissingCandidates ? 90 : 0))
                                Text(
                                    addedCount > 0
                                        ? "남은 후보 \(draft.candidates.count)개 확인하기" : "후보 \(draft.candidates.count)개 확인하기"
                                ).studioText(16).lineLimit(1).fixedSize(horizontal: true, vertical: false)
                            }
                        }.buttonStyle(.plain).accessibilityValue(showMissingCandidates ? "펼쳐짐" : "접힘")
                        Button {
                            showMissingCriteria.toggle()
                        } label: {
                            Image(systemName: "info.circle").studioText(16).foregroundStyle(.secondary)
                        }.buttonStyle(.plain).accessibilityLabel("누락 대사 후보 안내").help("누락 대사 후보 안내")
                            .popover(isPresented: $showMissingCriteria, arrowEdge: .bottom) {
                                VStack(alignment: .leading, spacing: 10) {
                                    Text("누락 대사 후보 안내").font(.headline)
                                    Text(
                                        "기존 자막과 실제로 겹치지 않는 음성 인식 구간을 찾아요. 0.25초 미만 발화와 경계 0.12초 이내 구간도 검토 후보에 포함해요. 짧은 발화는 앞뒤 자막에 이미 포함됐는지 확인해 주세요.\n\n인식되지 않은 음성이나 기존 자막과 겹치는 대사는 포함되지 않아요."
                                    ).studioText(14).fixedSize(horizontal: false, vertical: true)
                                }.padding(20).frame(width: 320)
                            }
                    }
                    if showMissingCandidates {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack {
                                Text("\(draft.selected.count)개 선택").font(.subheadline)
                                Spacer()
                                Button(draft.selected.count == draft.candidates.count ? "선택 해제" : "모두 선택") {
                                    s.project.missingSpeechDraft?.selected =
                                        draft.selected.count == draft.candidates.count ? [] : draft.candidates.map(\.id)
                                }.buttonStyle(.borderless).disabled(s.busy)
                            }
                            let candidateRows = LazyVStack(alignment: .leading, spacing: 10) {
                                ForEach(draft.candidates) { cue in
                                    VStack(alignment: .leading, spacing: 8) {
                                        Toggle(
                                            cue.timing,
                                            isOn: Binding(
                                                get: {
                                                    s.project.missingSpeechDraft?.selected.contains(cue.id) == true
                                                },
                                                set: { checked in
                                                    s.project.reviewedMissingCandidates = nil
                                                    s.project.missingSpeechDraft?.selected.removeAll { $0 == cue.id }
                                                    if checked { s.project.missingSpeechDraft?.selected.append(cue.id) }
                                                })
                                        ).disabled(s.busy)
                                        Text(cue.source).textSelection(.enabled)
                                        Text(cue.note).studioText(13).foregroundStyle(.secondary)
                                        DisclosureGroup("주변 기준 번역 확인") {
                                            ForEach(MissingSpeech.context(for: cue, baseline: draft.baseline)) {
                                                nearby in
                                                Text(nearby.timing + "\n" + nearby.translation).studioText(13)
                                                    .textSelection(.enabled)
                                            }
                                        }
                                        if !cue.translation.isEmpty {
                                            Text("추가할 번역: " + cue.translation).textSelection(.enabled)
                                        }

                                    }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(
                                        StudioDesign.subtle, in: RoundedRectangle(cornerRadius: 10))
                                }
                            }
                            if draft.candidates.count <= 3 {
                                candidateRows.fixedSize(horizontal: false, vertical: true)
                            } else {
                                ScrollView { candidateRows }.frame(height: 300)
                            }
                            HStack {
                                if draft.baseline.contains(where: { !$0.translation.isEmpty }) {
                                    Button("선택한 누락 후보만 API 번역") {
                                        if ready { s.translateMissingSpeech() } else { showConnection = true }
                                    }.buttonStyle(StudioButtonStyle()).disabled(s.busy || draft.selected.isEmpty)
                                    Button("검토한 번역만 추가") { s.applyTranslatedMissingSpeech() }
                                        .buttonStyle(StudioButtonStyle()).disabled(
                                            s.busy
                                                || !draft.candidates.contains {
                                                    draft.selected.contains($0.id) && !$0.translation.isEmpty
                                                })
                                } else {
                                    Button("선택한 원문 추가") { s.applyMissingSpeech() }
                                        .buttonStyle(StudioButtonStyle()).disabled(s.busy || draft.selected.isEmpty)
                                    Text("번역 전 자료 준비 · 무료").studioText(13).foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                        }.padding(.top, 12)
                    }
                }
            }.studioCard()
        }
    }
}
