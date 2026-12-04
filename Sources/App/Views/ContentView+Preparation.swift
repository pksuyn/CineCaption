import SwiftUI
import AppKit
import UniformTypeIdentifiers

extension ContentView {
    var filmInformationFields: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading) {
                Text("영화 제목")
                TextField("영화 원제", text: $s.project.name)
            }
            VStack(alignment: .leading) {
                Text("개봉 연도 · 선택")
                TextField("예: 2026", text: $s.project.year)
            }.frame(width: 150)
        }.textFieldStyle(StudioFieldStyle()).disabled(s.busy)
    }
    func attachmentHeader(
        _ title: String, icon: String, description: String, actionTitle: String, action: @escaping () -> Void
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).font(.system(size: 18)).frame(width: 22).padding(.top, 2)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.system(size: 16, weight: .semibold))
                Text(description).studioText(14).foregroundStyle(.secondary)
            }
            Spacer()
            Button(action: action) { Text(actionTitle).frame(width: 100) }.disabled(s.busy)
        }
    }
    var preparationView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 12) {
                        Text("영화 정보").font(StudioDesign.sectionTitle)
                        if researched {
                            completionLabel("자료 조사 완료")
                        }
                        Spacer(minLength: 0)
                    }
                    filmInformationFields
                    HStack(spacing: 12) {
                        Button("AI로 분석하기") {
                            filmAIIdentity = s.identity
                            filmAIResponse = ""
                            filmAINotice = ""
                            showFilmAI = true
                        }.buttonStyle(StudioButtonStyle()).disabled(
                            s.busy || s.project.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                || s.project.name == "새 영화")
                        Button("API로 분석하기") { if ready { s.research() } else { showConnection = true } }
                            .buttonStyle(StudioButtonStyle()).disabled(
                                s.busy || s.project.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                    || s.project.name == "새 영화")
                        if researched {
                            Button("조사 결과 보기") { processDetail = ProcessDetail(id: 1) }.buttonStyle(StudioButtonStyle())
                        }
                    }
                    if !researched && !connectionConfigured {
                        Text("상단에서 AI를 연결하면 영화 자료를 조사할 수 있어요.").studioText(13).foregroundStyle(.secondary)
                    }
                }.studioCard()
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: StudioDesign.headingGap) {
                        Text("자료 첨부").font(StudioDesign.sectionTitle)
                        Text("자막이나 영상·음성 하나만 있어도 돼요. 여러 자료를 넣으면 함께 참고해요.").foregroundStyle(.secondary)
                    }.padding(.bottom, 12)
                    attachmentHeader(
                        "자막 파일", icon: "doc.text",
                        description: s.project.subtitleFiles.isEmpty
                            ? "SRT·SMI 등의 자막 파일을 추가해 주세요." : "모든 자막을 함께 비교해 번역해요. 기준 자막은 시간을 정해요.",
                        actionTitle: "파일 추가하기"
                    ) { s.addSubtitleFiles() }
                    if !s.project.subtitleFiles.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(s.project.subtitleFiles) { file in
                                HStack(spacing: 12) {
                                    Button {
                                        s.choosePrimary(file.id)
                                    } label: {
                                        HStack(spacing: 12) {
                                            Image(
                                                systemName: file.id == "primary" ? "largecircle.fill.circle" : "circle"
                                            ).studioText(20).foregroundStyle(
                                                file.id == "primary" ? StudioDesign.brand : Color.secondary)
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(file.name).lineLimit(2)
                                                Text(
                                                    "\(file.captions.count)개 대사"
                                                        + (file.id == "primary" ? " · 기본 자막 / 시간 기준" : " · 비교 자료")
                                                ).studioText(13).foregroundStyle(.secondary)
                                            }
                                            Spacer()
                                        }.padding(.vertical, 16).padding(.leading, 16).contentShape(Rectangle())
                                    }.buttonStyle(.plain).disabled(s.busy).help("이 파일을 기본 자막으로 선택").accessibilityLabel(
                                        file.name + (file.id == "primary" ? " · 기본 자막" : " · 기본 자막으로 선택"))
                                    Button {
                                        s.removeAttachment(file.id)
                                    } label: {
                                        Image(systemName: "trash").frame(width: 20, height: 20)
                                    }.buttonStyle(.plain).accessibilityLabel("첨부 파일 삭제").disabled(s.busy).help(
                                        file.name + " 첨부 삭제"
                                    ).padding(.trailing, 16)
                                }.background(
                                    file.id == "primary" ? StudioDesign.brand.opacity(0.07) : StudioDesign.subtle,
                                    in: RoundedRectangle(cornerRadius: 12))
                            }
                        }
                    }
                    Divider().padding(.vertical, 12)
                    attachmentHeader(
                        "영상·음성 파일", icon: "film", description: "음성에서 대사와 시간을 추출해요.",
                        actionTitle: s.mediaPath.isEmpty ? "파일 추가하기" : "파일 바꾸기"
                    ) { s.chooseMedia() }
                    if !s.mediaPath.isEmpty || s.project.audio != nil {
                        VStack(alignment: .leading, spacing: 16) {
                            VStack(alignment: .leading, spacing: 16) {
                                Text("음성 인식 설정").font(.system(size: 17, weight: .semibold)).padding(.bottom, 6)
                                HStack {
                                    Label(
                                        s.mediaPath.isEmpty
                                            ? (s.project.audio?.speech.name ?? "음성 자료")
                                            : URL(fileURLWithPath: s.mediaPath).lastPathComponent,
                                        systemImage: "waveform"
                                    ).lineLimit(2)
                                    Spacer()
                                    Button {
                                        s.removeAttachment("media")
                                    } label: {
                                        Image(systemName: "trash").frame(width: 20, height: 20)
                                    }.buttonStyle(.plain).accessibilityLabel("영상·음성 파일 삭제").help("첨부 파일 삭제").disabled(
                                        s.busy)
                                }
                                Divider()
                                audioLanguagePicker
                                audioPrecisionPicker
                                audioTrackPicker
                                if s.project.audio == nil {
                                    Button(s.busy ? "음성을 인식하고 있어요…" : s.probingAudio ? "음성 정보 확인 중…" : "음성 인식하기") {
                                        s.recognizeSpeech()
                                    }
                                    .buttonStyle(StudioButtonStyle())
                                    .disabled(s.busy || s.probingAudio || s.audioTracks.isEmpty || s.mediaPath.isEmpty)
                                    Text("음성 인식을 마쳐야 다음 단계로 넘어갈 수 있어요.").studioText(13).foregroundStyle(.secondary)
                                } else {
                                    Button("처음부터 다시 인식") { confirmFreshSpeech = true }
                                        .buttonStyle(StudioButtonStyle())
                                        .disabled(
                                            s.busy || s.probingAudio || s.audioTracks.isEmpty || s.mediaPath.isEmpty)
                                }
                            }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
                                .background(StudioDesign.subtle, in: RoundedRectangle(cornerRadius: 12))
                            if let audio = s.project.audio {
                                VStack(alignment: .leading, spacing: 18) {
                                    HStack {
                                        Text("음성 인식 결과").font(.system(size: 17, weight: .semibold))
                                        completionLabel("음성 인식 완료")
                                        Button {
                                            confirmResetSpeech = true
                                        } label: {
                                            Image(systemName: "arrow.uturn.backward").font(
                                                .system(size: 14, weight: .medium)
                                            )
                                            .frame(width: 28, height: 28).contentShape(Rectangle())
                                        }.buttonStyle(.plain).foregroundStyle(.secondary).disabled(s.busy)
                                            .help("음성 인식 결과 되돌리기").accessibilityLabel("음성 인식 결과 되돌리기")
                                        Spacer(minLength: 0)
                                    }
                                    VStack(alignment: .leading, spacing: 18) {
                                        timingActions(audio, showDetails: true)
                                        Divider()
                                        HStack(alignment: .center, spacing: 16) {
                                            VStack(alignment: .leading, spacing: 6) {
                                                Text("누락 대사 확인").font(.system(size: 15, weight: .semibold))
                                                Text("‘2. 번역하기’에서 확인하고 추가해요.").studioText(14).foregroundStyle(
                                                    .secondary)
                                            }
                                            Spacer(minLength: 0)
                                            Text("다음 단계").font(.system(size: 12, weight: .medium))
                                                .padding(.horizontal, 10).padding(.vertical, 5)
                                                .background(StudioDesign.subtle, in: Capsule())
                                        }
                                    }
                                }.padding(20).background(StudioDesign.subtle, in: RoundedRectangle(cornerRadius: 12))
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }.studioCard()
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 10) {
                        Text("번역에 참고할 내용").font(StudioDesign.sectionTitle)
                        Text("선택").studioText(13).foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 24) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("알려주고 싶은 내용")
                            StudioTextEditor(text: $s.project.background)
                        }
                        VStack(alignment: .leading, spacing: 10) {
                            Text("인물 관계·말투·호칭")
                            StudioTextEditor(text: $s.project.voices)
                        }
                    }.disabled(s.busy)
                }.studioCard()

            }.studioText(16).studioPage()
        }.background(StudioDesign.canvas)
    }
    var audioLanguagePicker: some View {
        HStack(alignment: .center, spacing: 16) {
            Text("음성 언어").font(.system(size: 15, weight: .semibold)).frame(width: 90, alignment: .leading)
            Picker("음성 언어", selection: $s.audioLanguage) {
                Text("자동 감지").tag("auto")
                Text("스페인어").tag("es")
                Text("영어").tag("en")
                Text("프랑스어").tag("fr")
                Text("일본어").tag("ja")
                Text("한국어").tag("ko")
                Text("독일어").tag("de")
                Text("중국어").tag("zh")
            }.labelsHidden().pickerStyle(.menu).controlSize(.large)
        }.frame(maxWidth: .infinity, alignment: .leading).disabled(s.busy)
    }
    var audioPrecisionPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 16) {
                Text("인식 방식").font(.system(size: 15, weight: .semibold)).frame(width: 90, alignment: .leading)
                Picker("인식 방식", selection: $s.audioPrecision) {
                    Text("정밀 · 시간 더 소요").tag("large")
                    Text("빠르게").tag("small")
                }.labelsHidden().pickerStyle(.menu).controlSize(.large)
            }
            Text("음성은 이 컴퓨터에서 처리해요. 처음 사용할 때 인식 모델을 내려받습니다. 정밀 인식도 불확실한 대사는 직접 확인해야 해요.").studioText(13)
                .foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading).disabled(s.busy)
    }
    var audioTrackPicker: some View {
        HStack(alignment: .center, spacing: 16) {
            Text("인식할 음성").font(.system(size: 15, weight: .semibold)).frame(width: 90, alignment: .leading)
            VStack(alignment: .leading, spacing: 8) {
                if s.probingAudio {
                    Text("파일의 음성 정보를 확인하고 있어요…").foregroundStyle(.secondary)
                } else if !s.audioTracks.isEmpty {
                    Picker(
                        "인식할 음성",
                        selection: Binding(
                            get: { s.audioTrack },
                            set: { value in
                                if value != s.audioTrack {
                                    s.audioTrack = value
                                    s.project.audio = nil
                                    s.project.analysis = ""
                                }
                            })
                    ) { ForEach(s.audioTracks) { track in Text(track.label).tag(track.id) } }.labelsHidden()
                        .pickerStyle(.menu).controlSize(.large).disabled(s.busy)
                } else {
                    Text(s.audioProbeMessage.isEmpty ? "파일을 넣으면 선택할 음성이 보여요." : s.audioProbeMessage).foregroundStyle(
                        .secondary)
                    if !s.mediaPath.isEmpty { Button("음성 정보 다시 읽기") { s.inspectAudioTracks() }.disabled(s.busy) }
                }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
