import FramecheckCore
import SwiftUI

struct ContentView: View {
    @Environment(PostProject.self) private var project
    @AppStorage("showPreview") private var showPreview = true
    @State private var isDropTargeted = false

    var body: some View {
        @Bindable var project = project

        NavigationSplitView {
            PhotoSidebar()
                .navigationSplitViewColumnWidth(min: 190, ideal: 230, max: 320)
        } detail: {
            Group {
                if project.photos.isEmpty {
                    EmptyState()
                } else {
                    EditorView()
                }
            }
            .frame(minWidth: 420)
        }
        .inspector(isPresented: $showPreview) {
            PreviewPane(showsPopOutButton: true)
                .inspectorColumnWidth(min: 340, ideal: 400, max: 560)
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                AspectPicker()
            }
            ToolbarItemGroup(placement: .primaryAction) {
                Button { project.chooseAndImport() } label: {
                    Label("Add Photos", systemImage: "plus")
                }
                .help("Add photos (⌘O)")
                Button { project.chooseAndExport() } label: {
                    Label("Export", systemImage: "square.and.arrow.up")
                }
                .help("Export cropped photos at Instagram size (⌘E)")
                .disabled(project.photos.isEmpty || project.isExporting)
                Button { showPreview.toggle() } label: {
                    Label("Preview", systemImage: "iphone")
                }
                .help(showPreview ? "Hide preview" : "Show preview")
            }
        }
        .onDrop(of: [.fileURL, .image], isTargeted: $isDropTargeted) { providers in
            project.importProviders(providers)
            return true
        }
        .overlay {
            if isDropTargeted {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 3, dash: [10, 6]))
                    .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                    .padding(8)
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .bottom) {
            if project.isImporting || project.isExporting {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(project.isExporting ? "Exporting…" : "Adding photos…")
                }
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(.regularMaterial, in: Capsule())
                .padding(.bottom, 16)
            }
        }
        .alert("Framecheck", isPresented: Binding(
            get: { project.alertMessage != nil },
            set: { if !$0 { project.alertMessage = nil } }
        )) {
            Button("OK") { project.alertMessage = nil }
        } message: {
            Text(project.alertMessage ?? "")
        }
    }
}

struct AspectPicker: View {
    @Environment(PostProject.self) private var project

    var body: some View {
        @Bindable var project = project
        Picker("Aspect ratio", selection: $project.aspect) {
            ForEach(AspectPreset.allCases) { preset in
                Text(preset.label).tag(preset).help("\(preset.name) · \(Int(preset.exportSize.width))×\(Int(preset.exportSize.height))")
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .help("Aspect ratio for every photo in the post (⌘1–⌘5)")
    }
}

private struct EmptyState: View {
    @Environment(PostProject.self) private var project

    var body: some View {
        ContentUnavailableView {
            Label("No Photos Yet", systemImage: "photo.on.rectangle.angled")
        } description: {
            Text("Drag photos or a folder here, or add them from Finder.\nEvery photo gets the post's aspect ratio, and you can reframe each one.")
        } actions: {
            Button("Add Photos…") { project.chooseAndImport() }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
        }
    }
}
