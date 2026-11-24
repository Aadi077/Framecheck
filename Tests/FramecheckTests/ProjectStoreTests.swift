import Foundation
import XCTest
@testable import FramecheckCore

final class ProjectStoreTests: XCTestCase {
    private var directory: URL!
    private var store: ProjectStore!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appending(path: "framecheck-store-\(UUID())", directoryHint: .isDirectory)
        store = ProjectStore(directory: directory)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testNothingSavedLoadsNil() {
        XCTAssertNil(store.load())
    }

    func testSnapshotRoundTrips() throws {
        let id = UUID()
        let snapshot = ProjectSnapshot(
            items: [.init(id: id, name: "beach.jpg", file: "\(id).jpg", crop: CropState(center: CGPoint(x: 0.3, y: 0.6), zoom: 2.5))],
            aspect: .tall,
            caption: "Golden hour",
            selection: id
        )
        try store.save(snapshot)
        XCTAssertEqual(store.load(), snapshot)
    }

    func testImportCopiesFileAndCleanupRemovesOrphans() throws {
        let original = FileManager.default.temporaryDirectory.appending(path: "framecheck-original-\(UUID()).PNG")
        try Data("not really a png".utf8).write(to: original)
        defer { try? FileManager.default.removeItem(at: original) }

        let keepID = UUID(), dropID = UUID()
        let kept = try store.importFile(original, id: keepID)
        let dropped = try store.importFile(original, id: dropID)
        XCTAssertEqual(kept, "\(keepID.uuidString).png")

        // The copy survives the original going away.
        try FileManager.default.removeItem(at: original)
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.url(forFile: kept).path))

        store.removeFiles(notIn: [kept])
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.url(forFile: kept).path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.url(forFile: dropped).path))
    }
}
