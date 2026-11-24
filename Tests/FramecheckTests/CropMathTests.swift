import CoreGraphics
import Foundation
import XCTest
@testable import FramecheckCore

final class CropMathTests: XCTestCase {
    private let landscape = CGSize(width: 4000, height: 3000)
    private let portrait = CGSize(width: 3000, height: 4000)

    func testSquareCropOfLandscapeUsesFullHeightCentred() {
        let rect = CropMath.cropRect(imageSize: landscape, aspect: 1, state: .default)
        XCTAssertEqual(rect.height, 1, accuracy: 1e-9)
        XCTAssertEqual(rect.width, 0.75, accuracy: 1e-9)
        XCTAssertEqual(rect.midX, 0.5, accuracy: 1e-9)
    }

    func testPortraitCropOfPortraitUsesFullWidth() {
        let rect = CropMath.cropRect(imageSize: portrait, aspect: 4.0 / 5.0, state: .default)
        XCTAssertEqual(rect.width, 1, accuracy: 1e-9)
        // 3000 wide at 4:5 is 3750 tall, out of 4000.
        XCTAssertEqual(rect.height, 3750.0 / 4000.0, accuracy: 1e-9)
    }

    func testCropKeepsRequestedAspectInPixels() {
        for preset in AspectPreset.allCases {
            for size in [landscape, portrait, CGSize(width: 1000, height: 1000)] {
                let rect = CropMath.cropRect(imageSize: size, aspect: preset.ratio, state: CropState(center: .init(x: 0.3, y: 0.7), zoom: 1.7))
                let ratio = (rect.width * size.width) / (rect.height * size.height)
                XCTAssertEqual(ratio, preset.ratio, accuracy: 1e-9, "\(preset) on \(size)")
            }
        }
    }

    func testCentreIsClampedInsideImage() {
        let state = CropState(center: CGPoint(x: -5, y: 9), zoom: 2)
        let rect = CropMath.cropRect(imageSize: landscape, aspect: 1, state: state)
        XCTAssertEqual(rect.minX, 0, accuracy: 1e-9)
        XCTAssertEqual(rect.maxY, 1, accuracy: 1e-9)
        XCTAssertEqual(rect.height, 0.5, accuracy: 1e-9)
    }

    func testZoomIsLimited() {
        let clamped = CropMath.clamped(CropState(zoom: 0.2), imageSize: landscape, aspect: 1)
        XCTAssertEqual(clamped.zoom, 1)
        let big = CropMath.clamped(CropState(zoom: 100), imageSize: landscape, aspect: 1)
        XCTAssertEqual(big.zoom, CropMath.maxZoom)
    }

    func testGridThumbnailIsCentredThreeByFour() {
        let post = CropMath.cropRect(imageSize: portrait, aspect: AspectPreset.portrait.ratio, state: .default)
        let tile = CropMath.centeredSubrect(of: post, imageSize: portrait, aspect: gridTileRatio)
        let ratio = (tile.width * portrait.width) / (tile.height * portrait.height)
        XCTAssertEqual(ratio, gridTileRatio, accuracy: 1e-9)
        XCTAssertEqual(tile.midX, post.midX, accuracy: 1e-9)
        XCTAssertEqual(tile.midY, post.midY, accuracy: 1e-9)
        XCTAssertTrue(post.insetBy(dx: -1e-9, dy: -1e-9).contains(tile))
    }

    func testExportSizesMatchRatios() {
        for preset in AspectPreset.allCases {
            let size = preset.exportSize
            XCTAssertEqual(size.width, 1080)
            XCTAssertEqual(size.width / size.height, preset.ratio, accuracy: 0.01, "\(preset)")
        }
    }

    func testRenderProducesExportSize() throws {
        let context = try XCTUnwrap(CGContext(
            data: nil, width: 400, height: 300, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 400, height: 300))
        let image = try XCTUnwrap(context.makeImage())

        let crop = CropMath.cropRect(imageSize: CGSize(width: 400, height: 300), aspect: 0.8, state: .default)
        let output = try XCTUnwrap(Exporter.render(image, crop: crop, outputSize: AspectPreset.portrait.exportSize))
        XCTAssertEqual(output.width, 1080)
        XCTAssertEqual(output.height, 1350)

        let url = FileManager.default.temporaryDirectory.appending(path: "framecheck-test-\(UUID()).jpg")
        defer { try? FileManager.default.removeItem(at: url) }
        try Exporter.writeJPEG(output, to: url)
        XCTAssertEqual(ImageLoader.orientedPixelSize(.file(url)), CGSize(width: 1080, height: 1350))
    }
}
