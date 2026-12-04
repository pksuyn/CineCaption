import Foundation
@main struct SaveWorkflowTests {
    @MainActor static func main() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let recovery = dir.appendingPathComponent("Recovery.json")
        var original = Project(); original.name = "Legacy"
        try JSONEncoder().encode(original).write(to: recovery)
        let studio = Studio(recoveryOverride: recovery)
        precondition(studio.project.name == "Legacy" && studio.workingFile == nil)
        let file = dir.appendingPathComponent("Movie.cinecaption.json")
        studio.workingFile = file
        var changed = original; changed.name = "Updated"
        studio.autosave(changed)
        precondition((try? JSONDecoder().decode(Project.self, from: Data(contentsOf: file)))?.name == "Updated")
        changed.captions = [
            Caption(
                id: 0, number: "1", timing: "00:00:01,000 --> 00:00:03,000", source: "Hello",
                translation: "오늘\n저녁에 만나요.")
        ]
        studio.project = changed
        studio.project.name = "First edit"
        studio.scheduleAutosave()
        try await Task.sleep(nanoseconds: 100_000_000)
        studio.project.name = "Latest edit"
        studio.scheduleAutosave()
        precondition((try? JSONDecoder().decode(Project.self, from: Data(contentsOf: file)))?.name == "Updated")
        try await Task.sleep(nanoseconds: 1_700_000_000)
        precondition((try? JSONDecoder().decode(Project.self, from: Data(contentsOf: file)))?.name == "Latest edit")
        studio.autosave(changed)
        let reopened = Studio(recoveryOverride: recovery)
        precondition(reopened.workingFile == file && reopened.project.name == "Updated")
        precondition(reopened.project.captions[0].translation == "오늘\n저녁에 만나요.")
        reopened.workingFile = nil
        changed.name = "New project"; reopened.autosave(changed)
        precondition((try? JSONDecoder().decode(Project.self, from: Data(contentsOf: file)))?.name == "Updated")
        reopened.workingFile = dir.appendingPathComponent("missing/file.json")
        reopened.autosave(changed)
        precondition(reopened.saveNotice.contains("실패"))
        precondition(Studio(recoveryOverride: recovery).project.name == "New project")
        print("PASS: legacy recovery, named autosave, reopen association, new-project isolation, failure recovery")
    }
}
