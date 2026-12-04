import SwiftUI
import AppKit
@main struct ComparisonProbe {
    static var visible = Set<Int>()
    @MainActor static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let studio = Studio(
            recoveryOverride: URL(
                fileURLWithPath: CommandLine.arguments.count > 1
                    ? CommandLine.arguments[1] : "/nonexistent/cinecaption-test.json"))
        if CommandLine.arguments.count == 1 {
            studio.project.wholeRevision = WholeRevision(
                request: "대량 비교 테스트",
                items: (0..<2297).map {
                    RevisionItem(
                        id: $0, source: "Source \($0)", timing: "00:00:01,000 --> 00:00:03,000", before: "수정 전\n대사",
                        after: "수정 후\n대사", reason: $0 % 2 == 0 ? "검토 이유" : "")
                })
        }
        let drafts = [studio.project.wholeRevision].compactMap { $0 } + (studio.project.wholeRevisionHistory ?? [])
        guard let draft = drafts.first(where: { $0.changedItems.count == 2297 }) else {
            fatalError("Missing 2297-item fixture")
        }
        let start = Date()
        let host = NSHostingView(rootView: ContentView(s: studio).comparisonSheet(draft))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 780, height: 720), styleMask: [.titled], backing: .buffered,
            defer: false)
        window.contentView = host
        window.orderFront(nil)
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(1))
        print(
            "items=\(draft.changedItems.count), appeared=\(visible.count), elapsed=\(Date().timeIntervalSince(start))")
        do {
            precondition(!visible.isEmpty && visible.count < 100, "Must only materialize visible cards")
        }
        window.orderOut(nil)
    }
}
