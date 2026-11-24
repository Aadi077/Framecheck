import AppKit
import FramecheckCore
import Observation
import UniformTypeIdentifiers

/// One photo in the post: a downsampled preview for the UI plus where to reload it from for export.
struct Photo: Identifiable {
    let id: UUID
    let name: String
    /// File name of the copy kept in the project store.
    let file: String
    let source: PhotoSource
    let preview: CGImage
    /// Full-resolution, upright size in pixels.
    let pixelSize: CGSize
    var crop = CropState.default

    func cropRect(for aspect: AspectPreset) -> CGRect {
        CropMath.cropRect(imageSize: pixelSize, aspect: aspect.ratio, state: crop)
    }

    /// The 3:4 profile-grid thumbnail Instagram cuts from the middle of the post.
    func gridRect(for aspect: AspectPreset) -> CGRect {
        CropMath.centeredSubrect(of: cropRect(for: aspect), imageSize: pixelSize, aspect: gridTileRatio)
    }
}

/// The post being planned: its photos in carousel order, the shared aspect ratio and the caption.
/// Saved automatically, so it comes back after quitting or updating the app.
@MainActor @Observable
final class PostProject {
    var photos: [Photo] = [] { didSet { scheduleSave() } }
    var selection: Photo.ID? { didSet { scheduleSave() } }
    /// Instagram uses one aspect ratio for every photo in a carousel, so it's set per post.
    var aspect: AspectPreset = .portrait { didSet { scheduleSave() } }
    var caption: String = "" { didSet { scheduleSave() } }
    var username: String = "your_username" {
        didSet { UserDefaults.standard.set(username, forKey: "username") }
    }
    var isImporting = false
    var isExporting = false
    var alertMessage: String?

    @ObservationIgnored private let store = ProjectStore.standard()
    /// True until the saved project has loaded, so an empty start doesn't overwrite it.
    @ObservationIgnored private var isRestoring = true
    @ObservationIgnored private var saveTask: Task<Void, Never>?

    init() {
        if let saved = UserDefaults.standard.string(forKey: "username"), !saved.isEmpty { username = saved }
        restore()
    }

    var selectedIndex: Int? { photos.firstIndex { $0.id == selection } }

    // MARK: Saving

    private func restore() {
        guard let snapshot = store.load() else {
            isRestoring = false
            return
        }
        aspect = snapshot.aspect
        caption = snapshot.caption
        // Clear out copies left by a crash mid-import, before any new import starts copying.
        store.removeFiles(notIn: Set(snapshot.items.map(\.file)))
        guard !snapshot.items.isEmpty else {
            isRestoring = false
            return
        }
        isImporting = true
        let store = store
        Task {
            let restored = await Task.detached(priority: .userInitiated) {
                snapshot.items.compactMap { item -> Photo? in
                    let source = PhotoSource.file(store.url(forFile: item.file))
                    guard let preview = ImageLoader.load(source, maxPixelSize: ImageLoader.previewMaxPixelSize) else { return nil }
                    let size = ImageLoader.orientedPixelSize(source) ?? CGSize(width: preview.width, height: preview.height)
                    return Photo(id: item.id, name: item.name, file: item.file, source: source, preview: preview, pixelSize: size, crop: item.crop)
                }
            }.value
            // Photos opened while restoring (e.g. from the command line) go after the saved ones.
            photos = restored + photos
            if selection == nil || !photos.contains(where: { $0.id == selection }) {
                selection = photos.first { $0.id == snapshot.selection }?.id ?? photos.first?.id
            }
            isImporting = false
            isRestoring = false
            saveNow()
        }
    }

    private func scheduleSave() {
        guard !isRestoring else { return }
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    /// Writes the project to disk right away (also called when the app quits).
    func saveNow() {
        guard !isRestoring else { return }
        saveTask?.cancel()
        let snapshot = ProjectSnapshot(
            items: photos.map { .init(id: $0.id, name: $0.name, file: $0.file, crop: $0.crop) },
            aspect: aspect,
            caption: caption,
            selection: selection
        )
        do {
            try store.save(snapshot)
        } catch {
            alertMessage = "Couldn't save your post: \(error.localizedDescription)"
        }
    }

    // MARK: Editing

    func remove(_ ids: Set<Photo.ID>) {
        guard !ids.isEmpty else { return }
        let oldIndex = selectedIndex ?? 0
        let removed = photos.filter { ids.contains($0.id) }
        photos.removeAll { ids.contains($0.id) }
        if let selection, ids.contains(selection) {
            self.selection = photos.isEmpty ? nil : photos[min(oldIndex, photos.count - 1)].id
        }
        saveNow()
        removed.forEach { store.removeFile($0.file) }
    }

    func removeAll() {
        remove(Set(photos.map(\.id)))
    }

    func move(from offsets: IndexSet, to destination: Int) {
        photos.move(fromOffsets: offsets, toOffset: destination)
    }

    func makeCover(_ id: Photo.ID) {
        guard let index = photos.firstIndex(where: { $0.id == id }) else { return }
        photos.insert(photos.remove(at: index), at: 0)
    }

    func resetCrop(_ id: Photo.ID) {
        guard let index = photos.firstIndex(where: { $0.id == id }) else { return }
        photos[index].crop = .default
    }

    func selectNeighbor(_ step: Int) {
        guard !photos.isEmpty else { return }
        let index = selectedIndex ?? 0
        selection = photos[min(max(index + step, 0), photos.count - 1)].id
    }

    // MARK: Import

    func chooseAndImport() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.message = "Choose photos for your post"
        panel.prompt = "Add"
        guard panel.runModal() == .OK else { return }
        importURLs(panel.urls)
    }

    func importURLs(_ urls: [URL]) {
        importSources(expandFolders(urls).map { (.file($0), $0.lastPathComponent) })
    }

    /// Handles drops from Finder (file URLs) and apps like Photos (image data).
    func importProviders(_ providers: [NSItemProvider]) {
        Task {
            var sources: [(PhotoSource, String)] = []
            for provider in providers {
                if let url = await provider.loadFileURL() {
                    sources += expandFolders([url]).map { (.file($0), $0.lastPathComponent) }
                } else if let data = await provider.loadImageData() {
                    sources.append((.data(data), provider.suggestedName ?? "Dropped photo"))
                }
            }
            importSources(sources)
        }
    }

    private func importSources(_ sources: [(PhotoSource, String)]) {
        guard !sources.isEmpty else { return }
        isImporting = true
        let store = store
        Task {
            let loaded = await Task.detached(priority: .userInitiated) {
                await withTaskGroup(of: (Int, Photo?).self) { group in
                    for (index, (source, name)) in sources.enumerated() {
                        group.addTask { (index, Self.makePhoto(source, name: name, store: store)) }
                    }
                    var results: [(Int, Photo?)] = []
                    for await result in group { results.append(result) }
                    return results.sorted { $0.0 < $1.0 }
                }
            }.value

            let photos = loaded.compactMap(\.1)
            let failed = loaded.count - photos.count
            self.photos += photos
            if selection == nil { selection = photos.first?.id }
            if !isRestoring { isImporting = false }
            if failed > 0 {
                alertMessage = failed == 1 ? "One file couldn't be opened as a photo." : "\(failed) files couldn't be opened as photos."
            }
            if self.photos.count > carouselLimit {
                alertMessage = "Instagram carousels hold up to \(carouselLimit) photos. You have \(self.photos.count)."
            }
        }
    }

    /// Checks the source is a readable image, copies it into the store and loads its preview.
    nonisolated private static func makePhoto(_ source: PhotoSource, name: String, store: ProjectStore) -> Photo? {
        guard ImageLoader.orientedPixelSize(source) != nil else { return nil }
        let id = UUID()
        let file: String
        do {
            switch source {
            case .file(let url): file = try store.importFile(url, id: id)
            case .data(let data): file = try store.importData(data, id: id)
            }
        } catch {
            return nil
        }
        let stored = PhotoSource.file(store.url(forFile: file))
        guard let preview = ImageLoader.load(stored, maxPixelSize: ImageLoader.previewMaxPixelSize) else {
            store.removeFile(file)
            return nil
        }
        let size = ImageLoader.orientedPixelSize(stored) ?? CGSize(width: preview.width, height: preview.height)
        return Photo(id: id, name: name, file: file, source: stored, preview: preview, pixelSize: size)
    }

    /// Replaces any folders with the images inside them, sorted by name.
    private func expandFolders(_ urls: [URL]) -> [URL] {
        urls.flatMap { url -> [URL] in
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue else {
                return [url]
            }
            let contents = (try? FileManager.default.contentsOfDirectory(
                at: url, includingPropertiesForKeys: [.contentTypeKey], options: [.skipsHiddenFiles]
            )) ?? []
            return contents
                .filter { (try? $0.resourceValues(forKeys: [.contentTypeKey]).contentType?.conforms(to: .image)) == true }
                .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        }
    }

    // MARK: Export

    /// Saves every photo cropped to the post's aspect ratio, at Instagram's resolution,
    /// into a new folder inside one the user picks.
    func chooseAndExport() {
        guard !photos.isEmpty, !isExporting else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.message = "Choose where to save the \(photos.count) cropped photo\(photos.count == 1 ? "" : "s")"
        panel.prompt = "Export Here"
        guard panel.runModal() == .OK, let parent = panel.url else { return }

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH.mm.ss"
        let folder = parent.appending(path: "Framecheck \(formatter.string(from: Date()))", directoryHint: .isDirectory)
        let jobs = photos.map { ($0.source, $0.cropRect(for: aspect), $0.name) }
        let outputSize = aspect.exportSize

        isExporting = true
        Task {
            let result = await Task.detached(priority: .userInitiated) { () -> Result<[URL], Error> in
                do {
                    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                    var written: [URL] = []
                    for (index, (source, crop, name)) in jobs.enumerated() {
                        guard let full = ImageLoader.load(source) else { throw Exporter.ExportError.unreadable(name) }
                        guard let image = Exporter.render(full, crop: crop, outputSize: outputSize) else {
                            throw Exporter.ExportError.renderFailed(name)
                        }
                        let url = folder.appending(path: String(format: "%02d.jpg", index + 1))
                        try Exporter.writeJPEG(image, to: url)
                        written.append(url)
                    }
                    return .success(written)
                } catch {
                    return .failure(error)
                }
            }.value

            isExporting = false
            switch result {
            case .success(let urls): NSWorkspace.shared.activateFileViewerSelecting(urls)
            case .failure(let error): alertMessage = error.localizedDescription
            }
        }
    }
}

private extension NSItemProvider {
    func loadFileURL() async -> URL? {
        guard hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) else { return nil }
        return await withCheckedContinuation { continuation in
            _ = loadObject(ofClass: URL.self) { url, _ in continuation.resume(returning: url) }
        }
    }

    func loadImageData() async -> Data? {
        guard hasItemConformingToTypeIdentifier(UTType.image.identifier) else { return nil }
        return await withCheckedContinuation { continuation in
            _ = loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                continuation.resume(returning: data)
            }
        }
    }
}
