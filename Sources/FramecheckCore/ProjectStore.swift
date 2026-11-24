import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Everything needed to bring a post back after the app quits: photo order, crops, ratio, caption.
public struct ProjectSnapshot: Codable, Equatable, Sendable {
    public struct Item: Codable, Equatable, Sendable {
        public var id: UUID
        public var name: String
        /// File name inside the store's photos folder.
        public var file: String
        public var crop: CropState

        public init(id: UUID, name: String, file: String, crop: CropState) {
            self.id = id
            self.name = name
            self.file = file
            self.crop = crop
        }
    }

    public var items: [Item]
    public var aspect: AspectPreset
    public var caption: String
    public var selection: UUID?

    public init(items: [Item] = [], aspect: AspectPreset = .portrait, caption: String = "", selection: UUID? = nil) {
        self.items = items
        self.aspect = aspect
        self.caption = caption
        self.selection = selection
    }
}

/// Keeps the current post on disk. Imported photos are copied in, so they survive the originals
/// being moved or deleted (drags from Photos are temporary files) and app restarts.
///
/// Lives in ~/Library/Application Support/Framecheck, or `$FRAMECHECK_DATA_DIR` if set.
public struct ProjectStore: Sendable {
    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    public static func standard() -> ProjectStore {
        if let override = ProcessInfo.processInfo.environment["FRAMECHECK_DATA_DIR"], !override.isEmpty {
            return ProjectStore(directory: URL(fileURLWithPath: override, isDirectory: true))
        }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return ProjectStore(directory: support.appending(path: "Framecheck", directoryHint: .isDirectory))
    }

    public var photosDirectory: URL { directory.appending(path: "Photos", directoryHint: .isDirectory) }
    private var snapshotURL: URL { directory.appending(path: "project.json") }

    public func url(forFile file: String) -> URL { photosDirectory.appending(path: file) }

    // MARK: Snapshot

    public func load() -> ProjectSnapshot? {
        guard let data = try? Data(contentsOf: snapshotURL) else { return nil }
        return try? JSONDecoder().decode(ProjectSnapshot.self, from: data)
    }

    public func save(_ snapshot: ProjectSnapshot) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(snapshot).write(to: snapshotURL, options: .atomic)
    }

    // MARK: Photos

    /// Copies a photo into the store and returns its stored file name.
    public func importFile(_ source: URL, id: UUID) throws -> String {
        try FileManager.default.createDirectory(at: photosDirectory, withIntermediateDirectories: true)
        let ext = source.pathExtension.isEmpty ? "jpg" : source.pathExtension.lowercased()
        let file = "\(id.uuidString).\(ext)"
        let destination = url(forFile: file)
        try? FileManager.default.removeItem(at: destination)
        try FileManager.default.copyItem(at: source, to: destination)
        return file
    }

    /// Writes dropped image data into the store and returns its stored file name.
    public func importData(_ data: Data, id: UUID) throws -> String {
        try FileManager.default.createDirectory(at: photosDirectory, withIntermediateDirectories: true)
        var ext = "jpg"
        if let source = CGImageSourceCreateWithData(data as CFData, nil),
           let type = CGImageSourceGetType(source).flatMap({ UTType($0 as String) }),
           let preferred = type.preferredFilenameExtension {
            ext = preferred
        }
        let file = "\(id.uuidString).\(ext)"
        try data.write(to: url(forFile: file), options: .atomic)
        return file
    }

    public func removeFile(_ file: String) {
        try? FileManager.default.removeItem(at: url(forFile: file))
    }

    /// Deletes stored photos no longer in the post (e.g. left over from a crash mid-import).
    public func removeFiles(notIn keep: Set<String>) {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: photosDirectory.path)) ?? []
        for file in files where !keep.contains(file) {
            removeFile(file)
        }
    }
}
