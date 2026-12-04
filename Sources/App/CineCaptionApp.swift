import SwiftUI
import AppKit

/// App entry point, window and menu commands.
@main struct CineCaptionApp: App {
    @StateObject private var studio = Studio()
    var body: some Scene {
        WindowGroup(
            "CineCaption \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") · 영화 자막 번역"
        ) {
            ContentView(s: studio).frame(minWidth: 960, minHeight: 540).onReceive(studio.$project) { _ in
                studio.scheduleAutosave()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                studio.autosave(studio.project)
            }
            .onDisappear { studio.autosave(studio.project) }
        }
        .defaultSize(width: 1120, height: 760)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("SRT 열기") { studio.load() }.keyboardShortcut("o").disabled(studio.busy)
                Button("비교 SRT 추가") { studio.loadReference() }.disabled(studio.busy || studio.project.captions.isEmpty)
                Button("작업 열기") { studio.load(projectFile: true) }.disabled(studio.busy)
            }
            CommandGroup(replacing: .saveItem) {
                Button("작업 저장") { studio.save() }.keyboardShortcut("s").disabled(studio.project.captions.isEmpty)
                Button("한국어 자막 저장하기") { studio.save(srt: true) }.keyboardShortcut("s", modifiers: [.command, .shift])
                    .disabled(studio.busy || studio.done == 0 || studio.done != studio.project.captions.count)
            }
        }
    }
}
