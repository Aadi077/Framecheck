import AppKit
import FramecheckCore
import SwiftUI

@main
struct FramecheckApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Window("Framecheck", id: "main") {
            ContentView()
                .environment(appDelegate.project)
        }
        .defaultSize(width: 1280, height: 820)
        .commands { FramecheckCommands(project: appDelegate.project) }

        Window("Preview", id: "preview") {
            PreviewPane(showsPopOutButton: false)
                .environment(appDelegate.project)
                .frame(minWidth: 340, minHeight: 560)
        }
        .defaultSize(width: 440, height: 860)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let project = PostProject()
    private var terminationSignal: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // `kill` (used by scripts/run.sh to relaunch after a rebuild) quits normally, so the post is saved.
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler { NSApp.terminate(nil) }
        source.resume()
        terminationSignal = source

        // `Framecheck a.jpg b.jpg` (or `open -a Framecheck --args …`) starts with those photos.
        let files = CommandLine.arguments.dropFirst()
            .filter { !$0.hasPrefix("-") && FileManager.default.fileExists(atPath: $0) }
            .map { URL(fileURLWithPath: $0) }
        if !files.isEmpty { project.importURLs(files) }
    }

    /// Photos dropped on the Dock icon or opened with "Open With → Framecheck".
    func application(_ application: NSApplication, open urls: [URL]) {
        project.importURLs(urls)
    }

    func applicationWillTerminate(_ notification: Notification) {
        project.saveNow()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

struct FramecheckCommands: Commands {
    let project: PostProject
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Add Photos…") { project.chooseAndImport() }
                .keyboardShortcut("o")
            Button("Export Cropped Photos…") { project.chooseAndExport() }
                .keyboardShortcut("e")
                .disabled(project.photos.isEmpty || project.isExporting)
        }

        CommandMenu("Post") {
            ForEach(Array(AspectPreset.allCases.enumerated()), id: \.element) { index, preset in
                Toggle("\(preset.name) (\(preset.label))", isOn: Binding(
                    get: { project.aspect == preset },
                    set: { if $0 { project.aspect = preset } }
                ))
                .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")))
            }
            Divider()
            Button("Previous Photo") { project.selectNeighbor(-1) }
                .keyboardShortcut("[")
            Button("Next Photo") { project.selectNeighbor(1) }
                .keyboardShortcut("]")
            Divider()
            Button("Make Cover Photo") { if let id = project.selection { project.makeCover(id) } }
                .disabled(project.selection == nil)
            Button("Reset Crop") { if let id = project.selection { project.resetCrop(id) } }
                .keyboardShortcut("r")
                .disabled(project.selection == nil)
            Button("Remove Photo") { if let id = project.selection { project.remove([id]) } }
                .disabled(project.selection == nil)
            Button("Remove All Photos…") { confirmRemoveAll() }
                .disabled(project.photos.isEmpty)
            Divider()
            Button("Show Preview Window") { openWindow(id: "preview") }
                .keyboardShortcut("p", modifiers: [.command, .shift])
        }
    }

    private func confirmRemoveAll() {
        let alert = NSAlert()
        alert.messageText = "Remove all \(project.photos.count) photos?"
        alert.informativeText = "This starts a new post. Your original photos aren't touched."
        alert.addButton(withTitle: "Remove All")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn { project.removeAll() }
    }
}
